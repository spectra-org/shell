pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pam
import QtQuick
import "../../core"
import "defaults.js" as Defaults

// Lockscreen state, data only: the design draws a WlSessionLock while `locked` (overlay windows in preview).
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
        // The start lock: looked for once per qs process; taken by the shell.
        property bool startChecked: false
        property bool startLock: false

        onLoaded: {
            if (!startChecked) {
                startChecked = true;
                root.lockAtStart();
            }
            root.restored = true;
        }
    }

    readonly property bool locked: persist.locked
    readonly property string focusedName: persist.focusedName
    // False until the persisted state is back (the design holds the lock until then).
    property bool restored: false
    // Set by the design: the compositor confirmed the session lock.
    property bool confirmed: false
    // What the daemon is told: a real lock once confirmed and settled (no
    // lock-in left: a sleep waits for the whole lock); the unlock hold already
    // counts as unlocked, so a request (sleep, idle, CLI) relocks via `requested`.
    readonly property bool reported: preview !== "" ? (locked && !unlocking) : (locked && confirmed && !unlocking && settle.settled)

    // Whole at once, no lock-in: the daemon (sleep, session start) or our own start lock.
    readonly property bool atOnce: Daemon.state?.lock_at_once === true || persist.startLock
    readonly property LockSettle settle: LockSettle {}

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

    readonly property var defaultInfo: Defaults.info // LockInfo::default(), without a daemon
    readonly property var info: Daemon.state?.lock ?? defaultInfo

    // The finger (171): the daemon says whether a reader with an enrolled
    // finger is there ("off" without a daemon: no conversation in probes
    // or tools that lock without one), whether the lid is closed and
    // whether the machine is going to sleep (it runs with the screens off).
    readonly property var fingerInfo: Daemon.state?.lock_fingerprint ?? null
    readonly property string fingerReader: fingerInfo?.reader ?? "off"
    readonly property bool lidClosed: fingerInfo?.lid_closed === true
    // How the last unlock went: "", "password" or "finger".
    property string unlockedBy: ""
    // The login keyring (true, false or null) and its step (LockKeyring).
    property alias keyringLocked: keyringState.locked
    property alias keyringStep: keyringState.step
    // A finger unlocked, but the keyring still wants the password.
    readonly property bool keyringStillLocked: unlockedBy === "finger" && keyringLocked === true
    readonly property LockKeyring keyring: LockKeyring {
        id: keyringState
        busy: root.busy
        onSkipped: root.unlock()
    }
    readonly property LockFingerprint finger: LockFingerprint {
        reader: root.fingerReader
        configDirectory: root.pamDirectory
        // Real locks once the compositor confirmed, or the `pam` preview.
        wanted: root.fingerReader !== "off" && root.locked && root.restored && !root.unlocking && (root.preview === "pam" || (root.preview === "" && root.confirmed)) && !root.keyringStep
        // Stopped before fprintd suspends the reader.
        asleep: root.lidClosed || root.fingerInfo?.sleeping === true
        rearm: root.fingerInfo?.rearm ?? 0
        freshAfter: root.info.fingerprint_fresh_ms ?? 1500
        fingerPresent: root.fingerInfo?.finger_present === true
        noMatches: root.fingerInfo?.no_matches ?? 0
        onMatched: root.fingerUnlock()
        onDroppedMatch: LockDebug.log("", "fingerprint match right after the lock or a wake: dropped, asking again")
    }
    readonly property string pamDirectory: info.pam_dir ?? (Quickshell.shellDir + "/assets/pam.d")

    // UPower is on the system bus (daemon probe); false: the battery card
    // shows only the phone and never starts the UPower service.
    readonly property bool upower: info.upower !== false

    // Entries: cards (default) or chips.
    readonly property string widgets: info.widgets === "chips" ? "chips" : "cards"
    // The battery entry: "devices" (default) or "power".
    readonly property string batteryLook: info.battery?.look === "power" ? "power" : "devices"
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

    // `at_start` from the cache, before the session lock exists: qs shows the lock first.
    function lockAtStart() {
        if (preview !== "" || info.at_start !== true || !info.enable || !start.wanted())
            return;
        LockDebug.begin("lock at start (shell)");
        persist.startLock = true;
        engage();
    }

    readonly property LockStart start: LockStart {}

    function lock() {
        // Ignores info.enable and preview on purpose: already locked, fail closed like keepLocked(). lockedAt stays, so a relock never fades from the desktop.
        if (locked && unlocking) {
            if (pam.active)
                pam.abort();
            busy = false;
            unlocking = false;
            unlockTimer.stop();
            settle.start();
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
        if (animate && !atOnce && lockFrom === "desktop" && LockShots.wanted)
            LockShots.start(engage);
        else
            engage();
    }

    function engage() {
        if (locked || !info.enable)
            return;
        persist.focusedName = Hyprland.focusedMonitor?.name ?? "";
        lockedAt = Date.now();
        settle.start();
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
        finger.reset();
        keyring.check(fingerReader !== "off" && fingerReader !== "unavailable");
    }

    function fingerUnlock() {
        if (!locked || unlocking)
            return;
        LockDebug.log("", "fingerprint matched");
        unlockedBy = "finger";
        if (keyringLocked === true) {
            buffer = "";
            message = "";
            keyring.begin();
            return;
        }
        unlock();
    }

    function skipKeyring() {
        keyring.skip();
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
        keyring.poke();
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
        unlockTimer.stop();
        release(); // first: `reported` never reads locked in between
        unlocking = false;
    }

    function release() {
        if (pam.active)
            pam.abort();
        finger.stop();
        keyring.end();
        busy = false;
        buffer = "";
        LockDebug.log("", "released: Lock.locked = false");
        persist.locked = false;
        persist.startLock = false;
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
        unlockTimer.stop();
        release();
        unlocking = false;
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
        keyring.poke();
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
        keyring.hold();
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
                root.keyring.end();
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
