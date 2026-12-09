pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pam
import QtQuick
import "../../core"

// Lockscreen state. Data only, no visuals. The design draws a
// WlSessionLock while `locked` (or overlay windows in preview).
Singleton {
    id: root

    // Survives a Quickshell reload (any write under shell/ reloads it). It
    // MUST stay the first child: a Singleton hands each reloaded child the
    // old child at the same position, not by reloadableId.
    PersistentProperties {
        id: persist
        reloadableId: "spectraLock"

        property bool locked: false
        // Focused monitor when the lock started; "" when unknown.
        property string focusedName: ""

        onLoaded: root.restored = true
    }

    readonly property bool locked: persist.locked
    readonly property string focusedName: persist.focusedName
    // False until the persisted state is back after a (re)load; the design
    // holds the session lock on its own until then.
    property bool restored: false
    // Set by the design: the compositor confirmed the session lock.
    property bool confirmed: false
    // What the daemon is told: a real lock counts only once confirmed, and
    // the unlock hold (`unlocking`) already counts as unlocked, so a daemon
    // request (before-sleep lock, idle, `spectra lock`) reaches the shell and
    // relocks through `requested` below.
    readonly property bool reported: preview !== "" ? (locked && !unlocking) : (locked && confirmed && !unlocking)

    // SPECTRA_LOCK_PREVIEW: "" (real lock), "1" (no PAM) or "pam" (real PAM).
    readonly property string preview: {
        const v = Quickshell.env("SPECTRA_LOCK_PREVIEW") ?? "";
        return v === "1" || v === "pam" ? v : "";
    }
    // The typed password. Never logged.
    property string buffer: ""
    property string message: ""
    // True while PAM runs; keys are ignored then.
    property bool busy: false
    // Per submit: the password prompt was answered; PAM's own error text.
    property bool answered: false
    property string pamError: ""
    // Per submit: waiting for the daemon's `keyring_ready` before PAM runs.
    property bool waking: false

    // Equal to LockInfo::default(), used without a daemon.
    readonly property var defaultInfo: ({
            enable: true,
            default: {
                entries: ["clock", "date", "password"],
                background: "wallpaper",
                color: "#000000",
                blur: 32
            },
            monitors: {},
            input: "main",
            input_monitors: [],
            pam_dir: null,
            animation: true,
            lock_from: "desktop",
            unlock_to: "desktop",
            animation_look: "blur",
            layout: "split",
            widgets: "cards",
            privacy: {
                media: "full",
                weather: "full",
                calendar: "full",
                notifications: "glance",
                battery: "full"
            }
        })
    readonly property var info: Daemon.state?.lock ?? defaultInfo

    // The finger (171): the daemon says whether a reader with an enrolled
    // finger is there ("off" without a daemon: no conversation in probes
    // or tools that lock without one), whether the lid is closed and
    // whether the screens are off.
    readonly property var fingerInfo: Daemon.state?.lock_fingerprint ?? null
    readonly property string fingerReader: fingerInfo?.reader ?? "off"
    readonly property bool lidClosed: fingerInfo?.lid_closed === true
    // How the last unlock went: "", "password" or "finger".
    property string unlockedBy: ""
    // The login keyring as the daemon last read it: true, false or null.
    property var keyringLocked: null
    // A finger unlocked, but the keyring still wants the password.
    readonly property bool keyringStillLocked: unlockedBy === "finger" && keyringLocked === true
    // KR1: a finger matched while the login keyring is locked: the lock
    // stays one step and asks for the password (pam_gnome_keyring needs
    // it); Esc or 10 s without a key unlock without it.
    property bool keyringStep: false
    readonly property LockFingerprint finger: LockFingerprint {
        reader: root.fingerReader
        configDirectory: root.pamDirectory
        // Real locks once the compositor confirmed, or the `pam` preview.
        wanted: root.fingerReader !== "off" && root.locked && root.restored && !root.unlocking && (root.preview === "pam" || (root.preview === "" && root.confirmed)) && !root.keyringStep
        asleep: root.lidClosed || root.fingerInfo?.screens_off === true
        fingerPresent: root.fingerInfo?.finger_present === true
        noMatches: root.fingerInfo?.no_matches ?? 0
        onMatched: root.fingerUnlock()
    }
    readonly property string pamDirectory: info.pam_dir ?? (Quickshell.shellDir + "/assets/pam.d")

    // Entries: cards (default) or chips.
    readonly property string widgets: info.widgets === "chips" ? "chips" : "cards"
    // A share is on or holding: no entry says more than a glance.
    readonly property bool sharing: Daemon.setting("privacy.lock", Daemon.state?.share_hold === true || (Daemon.state?.modes ?? []).includes("sharing")) === true

    // "hidden" | "glance" | "full" for a lock entry.
    function privacyOf(entry: string): string {
        const p = info.privacy?.[entry] ?? defaultInfo.privacy[entry] ?? "full";
        const level = p === "hidden" || p === "glance" ? p : "full";
        return sharing && level === "full" ? "glance" : level;
    }

    // Animation. The design reads these and plays the lock-in/out.
    readonly property bool animate: info.animation !== false
    readonly property string lockFrom: info.lock_from === "black" ? "black" : "desktop"
    readonly property string unlockTo: info.unlock_to === "desktop" ? "desktop" : "black"
    // "blur" (default) or "push".
    readonly property string animationLook: info.animation_look === "push" ? "push" : "blur"
    // True from an accepted unlock until the real release.
    // Design contract: a design calls finishUnlock() when its unlock
    // animation ends; a design without one calls it as soon as `unlocking`
    // turns true. Otherwise the 2 s timeout below releases the lock.
    property bool unlocking: false
    // When lock() last ran; 0 after a reload (not persisted) or keepLocked().
    property double lockedAt: 0
    // A lock arrived during `unlocking`: the design plays the lock-in again.
    signal relocked

    Timer {
        id: unlockTimer
        interval: 2000
        repeat: false
        onTriggered: {
            console.warn("spectra: unlock animation did not finish, unlocking");
            root.finishUnlock();
        }
    }

    function lock() {
        // Ignores info.enable and preview on purpose: already locked, fail closed like keepLocked(). lockedAt stays, so a relock never fades from the desktop.
        if (locked && unlocking) {
            if (pam.active)
                pam.abort();
            busy = false;
            unlocking = false;
            unlockTimer.stop();
            buffer = "";
            message = "";
            startFinger();
            relocked();
            return;
        }
        if (!info.enable || locked || LockShots.active)
            return;
        LockDebug.begin("lock requested");
        // Desktop snapshots (experimental, SPECTRA_LOCK_SNAPSHOT=1) come
        // first: they can't be taken under the lock (at most LockShots.capMs).
        if (animate && lockFrom === "desktop" && LockShots.wanted)
            LockShots.start(engage);
        else
            engage();
    }

    function engage() {
        if (locked || !info.enable)
            return;
        persist.focusedName = Hyprland.focusedMonitor?.name ?? "";
        lockedAt = Date.now();
        buffer = "";
        message = "";
        LockDebug.log("", "Lock.locked = true (the design creates the lock)");
        startFinger();
        persist.locked = true;
    }

    // A new lock: the finger's limits start over; the keyring is read
    // again (the design may say up front that a finger leaves it locked).
    function startFinger() {
        unlockedBy = "";
        keyringStep = false;
        keyringTimer.stop();
        keyringLocked = null;
        finger.reset();
        if (fingerReader !== "off" && fingerReader !== "unavailable")
            Daemon.send({
                type: "keyring_check"
            });
    }

    function fingerUnlock() {
        if (!locked || unlocking)
            return;
        LockDebug.log("", "fingerprint matched");
        unlockedBy = "finger";
        if (keyringLocked === true) {
            keyringStep = true;
            buffer = "";
            message = "";
            keyringTimer.restart();
            return;
        }
        unlock();
    }

    function skipKeyring() {
        if (!keyringStep)
            return;
        LockDebug.log("", "keyring step skipped");
        keyringStep = false;
        keyringTimer.stop();
        unlock();
    }

    // Esc: skips the keyring step, else clears the password.
    function dismiss() {
        if (keyringStep && !busy)
            skipKeyring();
        else
            clear();
    }

    // A key on the lock: a resting reader wakes, the keyring step waits on.
    function activity() {
        finger.poke();
        if (keyringStep && !busy)
            keyringTimer.restart();
    }

    Timer {
        id: keyringTimer
        interval: 10000
        onTriggered: if (!root.busy)
            root.skipKeyring()
    }

    function unlock() {
        if (unlocking)
            return;
        LockDebug.log("", "unlock accepted");
        if (animate && locked) {
            unlocking = true;
            buffer = "";
            unlockTimer.restart();
            return;
        }
        release();
    }

    // The design's animation is done.
    function finishUnlock() {
        if (!unlocking)
            return;
        unlocking = false;
        unlockTimer.stop();
        release();
    }

    function release() {
        if (pam.active)
            pam.abort();
        finger.stop();
        keyringStep = false;
        keyringTimer.stop();
        busy = false;
        buffer = "";
        LockDebug.log("", "released: Lock.locked = false");
        persist.locked = false;
        LockShots.clear();
    }

    // The design held the session lock across a reload, but the restored
    // state says unlocked (it was lost). Fail closed: stay locked, ignoring
    // `enable`, so the password is still needed to get in.
    function keepLocked() {
        if (locked || preview !== "")
            return;
        console.warn("spectra: lock state lost on reload; staying locked");
        lockedAt = 0;
        buffer = "";
        message = "";
        persist.locked = true;
    }

    // The design reports that the compositor ended or refused the session
    // lock while we still wanted it. Go back to unlocked so state matches
    // reality (the daemon is told false) and the next lock() works. No
    // automatic retry: a compositor that refuses would make it loop.
    // `lock_failed` drops the daemon's pending request (it ignores the
    // message when none is pending), so a later request locks again. Sent on
    // every loss: whether a request is pending is the daemon's to know.
    function lost() {
        if (!locked || preview !== "")
            return;
        console.warn("spectra: session lock ended by the compositor");
        unlocking = false;
        unlockTimer.stop();
        release();
        Daemon.send({
            type: "lock_failed"
        });
    }

    function viewFor(name) {
        return info.monitors?.[name] ?? info.default ?? defaultInfo.default;
    }

    function showsInput(name) {
        if (info.input === "all")
            return true;
        if (info.input === "focused")
            return focusedName === "" || focusedName === name;
        const list = info.input_monitors ?? [];
        return list.length === 0 || list.includes(name);
    }

    // The entry names a monitor's lock draws: `password` only where `input`,
    // appended there when the config lacks it.
    function entriesFor(name, input) {
        const list = (viewFor(name).entries ?? []).filter(e => e !== "password" || input);
        if (input && !list.includes("password"))
            list.push("password");
        return list;
    }

    // Whether the lock will put the field on `name`, known before locking:
    // with `input = "focused"` that is decided at the lock, so it reads no.
    function showsInputAhead(name) {
        return info.input !== "focused" && showsInput(name);
    }

    function type(text) {
        activity();
        if (busy || unlocking || !text)
            return;
        buffer += text;
    }

    function backspace() {
        activity();
        if (busy || unlocking)
            return;
        buffer = buffer.slice(0, -1);
    }

    function clear() {
        if (busy || unlocking)
            return;
        buffer = "";
    }

    function fail(text) {
        busy = false;
        buffer = "";
        message = text;
        if (keyringStep)
            keyringTimer.restart();
    }

    function submit() {
        if (busy || unlocking || !locked)
            return;
        if (preview === "1") {
            unlock();
            return;
        }
        // An empty Enter is no attempt: it must not feed pam_faillock.
        if (buffer === "")
            return;
        busy = true;
        keyringTimer.stop();
        answered = false;
        pamError = "";
        message = "";
        // pam_gnome_keyring unlocks only a running keyring daemon (with none,
        // e.g. after it crashed, the keyring stays locked): the daemon wakes
        // it first. Bounded: PAM runs anyway after the timer.
        if (Daemon.connected) {
            waking = true;
            wakeTimer.restart();
            Daemon.send({
                type: "keyring_wake"
            });
        } else {
            startPam();
        }
    }

    function startPam() {
        waking = false;
        wakeTimer.stop();
        if (!busy)
            return;
        if (pam.active)
            pam.abort();
        pam.configDirectory = pamDirectory;
        if (!pam.start())
            fail("Could not start authentication");
    }

    Timer {
        id: wakeTimer
        interval: 3500
        onTriggered: if (root.waking)
            root.startPam()
    }

    Connections {
        target: Daemon

        function onMessage(msg) {
            if (msg.type === "keyring_ready" && root.waking)
                root.startPam();
            else if (msg.type === "keyring_state")
                root.keyringLocked = msg.locked ?? null;
        }
    }

    PamContext {
        id: pam
        config: "spectra-lock"

        // Properties are set before this fires. Only one hidden (password)
        // prompt is answered per submit; any other prompt aborts.
        onPamMessage: {
            if (!root.busy)
                return;
            if (!pam.responseRequired) {
                if (pam.messageIsError && pam.message !== "")
                    root.pamError = pam.message;
                return;
            }
            if (pam.responseVisible || root.answered) {
                pam.abort();
                root.fail("Unexpected authentication prompt");
                return;
            }
            root.answered = true;
            pam.respond(root.buffer);
        }

        // Only Success unlocks; every other result keeps the lock. On an
        // internal error Quickshell emits `error`, then `completed(Error)`.
        onCompleted: result => {
            if (!root.busy)
                return;
            if (result === PamResult.Success) {
                if (root.keyringStep)
                    root.keyringLocked = false;
                else
                    root.unlockedBy = "password";
                root.keyringStep = false;
                root.unlock();
            } else if (result === PamResult.MaxTries) {
                root.fail("Too many attempts");
            } else if (result === PamResult.Failed) {
                root.fail("Wrong password");
            } else {
                root.fail(root.pamError || "Authentication error");
            }
        }

        onError: err => console.warn("spectra: pam error: " + PamError.toString(err))
    }

    onReportedChanged: Daemon.send({
        type: "locked",
        locked: root.reported
    })

    Connections {
        target: Daemon

        function onHello() {
            Daemon.send({
                type: "locked",
                locked: root.reported
            });
        }
    }

    readonly property bool requested: Daemon.state?.lock_request === true

    onRequestedChanged: {
        if (requested && (!locked || unlocking))
            lock();
    }

    Component.onCompleted: {
        if (requested && (!locked || unlocking))
            lock();
    }

    GlobalShortcut {
        appid: "spectra"
        name: "lock"
        description: "Lock the session"
        onPressed: root.lock()
    }
}
