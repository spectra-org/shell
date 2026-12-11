pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "steps.js" as Steps

// The welcome on the first login (173, WL1). Data only. The daemon keeps
// welcome.json and says when it is due (state.welcome); this opens the
// stepper on the focused monitor a moment after that (the lock at start
// comes first), walks the steps and tells the daemon what happened.
// Facts of other modules (the vault, the apps, the room) are bound in by
// the design (WelcomeHost); actions on them go out as actionAsked(step).
//   info:       state.welcome
//   available (what applies now), steps (taken at open, only grow),
//   current, index, skipped, passed, mark(id)
//   open, screenName, appOpen (a step's own window is out: the welcome
//               steps aside until that step is done or the window closes)
//   piece:      the shell's own window of the step is open (bound in)
//   show(), close() (Esc), next(), back(), skip(), skipAll(), finish(),
//   act() (the step's button), copy(text), recheck()
Singleton {
    id: root

    readonly property var defaultInfo: ({
            enable: true,
            done: false,
            due: false,
            open: 0,
            skipped: [],
            checks: [],
            checking: false,
            signed_in: false
        })
    readonly property var info: Daemon.state?.welcome ?? defaultInfo

    // Bound in by the design: null while the piece isn't there.
    //   vault: {signedIn, unlocked}
    //   apps:  {music, calendar, home}: installed
    //   room:  {needed}: home has an account and no room is set
    property var vault: null
    property var apps: ({})
    property var room: null
    // The Nextcloud app's summary (174): the step shows while it is there.
    readonly property var nextcloud: Daemon.state?.nextcloud ?? null
    // Only with the fingerprint feature and a reader.
    readonly property var fingerprint: Daemon.state?.fingerprint ?? null
    readonly property bool fingerReader: fingerprint?.enable === true && fingerprint?.reader === "ready"

    // What applies now; `steps` is taken from it once at open (after the
    // reader answers, 1 s at most), so nothing moves while it is open.
    readonly property var available: Steps.list({
        vault: vault !== null,
        nextcloud: nextcloud !== null,
        apps: apps,
        room: room?.needed === true,
        fingerprint: fingerReader
    })
    property var steps: []
    property string current: "hello"
    // `current` is always one of `steps`: they only grow while open.
    readonly property int index: steps.indexOf(current)
    // Left with Continue (not skipped): a step without a goal counts as done.
    property var passed: []
    // Waiting for the reader before the steps are taken.
    property bool opening: false
    property var skipped: []
    property bool open: false
    property string screenName: ""
    property bool appOpen: false
    // The shell's own window or panel of the current step is open (home,
    // the fingerprints, music in the shell): bound in by the design.
    property bool piece: false

    signal actionAsked(string step)

    // The step's window: another app's by its class (only the class is
    // read, never a title), or the shell's own piece.
    readonly property bool stepWindow: {
        if (!appOpen)
            return false;
        if (piece)
            return true;
        const classes = Steps.classes(current);
        return classes.length > 0 && Hyprland.toplevels.values.some(t => classes.includes(t.wayland?.appId ?? t.lastIpcObject?.class ?? ""));
    }
    // Seen open since the step asked for it: its close brings the welcome back.
    property bool stepSeen: false
    onStepWindowChanged: {
        if (stepWindow)
            stepSeen = true;
        else if (appOpen && stepSeen)
            Qt.callLater(() => {
                if (root.appOpen && !root.stepWindow)
                    root.comeBack();
            });
    }

    // The step's own goal is reached (signed in, an account added).
    function stepDone(id: string): bool {
        if (id === "vault")
            return vault?.signedIn === true;
        if (id === "nextcloud")
            return nextcloud?.signed_in === true;
        if (Steps.isApp(id))
            return AppAccounts.facts(id) !== null && !AppAccounts.noAccount(id);
        if (id === "room")
            return room?.needed !== true;
        if (id === "fingerprint")
            return (fingerprint?.fingers ?? []).length > 0;
        return false;
    }
    readonly property bool currentDone: stepDone(current)
    onCurrentDoneChanged: {
        if (currentDone && appOpen)
            comeBack();
    }

    function send(op: string, extra: var): void {
        Daemon.send(Object.assign({
            type: "welcome",
            op: op
        }, extra ?? {}));
    }

    function show(): void {
        if (open) {
            comeBack();
            return;
        }
        if (opening)
            return;
        screenName = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
        opening = true;
        if (fingerprint?.enable === true && fingerprint.reader === "unknown") {
            Daemon.send({
                type: "fingerprint",
                op: "refresh"
            });
            readerWait.restart();
        } else
            begin();
    }
    function begin(): void {
        readerWait.stop();
        if (!opening)
            return;
        opening = false;
        steps = available.slice();
        current = steps[0];
        skipped = [];
        passed = [];
        appOpen = false;
        open = true;
        send("shown");
    }
    readonly property string readerNow: fingerprint?.reader ?? "unknown"
    onReaderNowChanged: if (opening && readerNow !== "unknown")
        begin()
    Timer {
        id: readerWait
        interval: 1000
        onTriggered: root.begin()
    }
    onAvailableChanged: if (open)
        steps = Steps.merge(steps, available)

    // How the rail marks a step: "current", "done" (its goal reached, passed
    // without one, or it stopped applying), "skip" or "".
    function mark(id: string): string {
        if (id === current)
            return "current";
        if (stepDone(id) || !available.includes(id) || (passed.includes(id) && Steps.words(id).action === ""))
            return "done";
        if (skipped.includes(id))
            return "skip";
        return "";
    }
    // Esc: not finished; it shows again on the next login.
    function close(): void {
        if (!open)
            return;
        open = false;
        opening = false;
        appOpen = false;
        send("close");
    }
    function goTo(id: string): void {
        if (steps.includes(id))
            current = id;
        appOpen = false;
    }
    function next(): void {
        if (!passed.includes(current))
            passed = [...passed, current];
        goTo(steps[Math.min(index + 1, steps.length - 1)]);
    }
    function back(): void {
        goTo(steps[Math.max(index - 1, 0)]);
    }
    function skip(): void {
        if (!skipped.includes(current) && !stepDone(current))
            skipped = [...skipped, current];
        goTo(steps[Math.min(index + 1, steps.length - 1)]);
    }
    // What is left: the skipped steps and every step after this one.
    function left(): var {
        const rest = steps.slice(index).filter(s => s !== "done" && !stepDone(s));
        return [...new Set([...skipped, ...rest])];
    }
    function skipAll(): void {
        send("skip", {
            skipped: left()
        });
        open = false;
        appOpen = false;
    }
    function finish(): void {
        send("done", {
            skipped: skipped
        });
        open = false;
        appOpen = false;
    }
    // The step's button: opens the app's own sign-in over the stepper.
    function act(): void {
        const id = current;
        if (id === "fingerprint")
            Daemon.send({
                type: "fingerprint",
                op: "open"
            });
        else if (Steps.isApp(id))
            AppAccounts.addAccount(id);
        else
            actionAsked(id);
        stepSeen = false;
        appOpen = Steps.opensWindow(id);
    }
    // The step is done, its window closed, or "Back to the welcome": the
    // welcome's layer maps again, in front and focused.
    function comeBack(): void {
        appOpen = false;
    }
    function backToWelcome(): void {
        comeBack();
    }
    // A step's icon, title, text and button (steps.js).
    function words(id: string): var {
        return Steps.words(id);
    }
    function waitFor(id: string): string {
        return Steps.waitFor(id);
    }
    function recheck(): void {
        send("check");
    }
    function copy(text: string): void {
        Quickshell.clipboardText = text;
    }

    // Shows itself a moment after it is due: the lock at start, a game or
    // a share would make it not due again before then.
    Timer {
        running: root.info.due === true && !root.open
        interval: 4000
        onTriggered: {
            if (root.info.due === true && !root.open)
                root.show();
        }
    }

    // `spectra welcome` and the launcher row bump state.welcome.open; the
    // first value seen (the state cache, a reconnect) opens nothing.
    readonly property int openAsked: info.open ?? 0
    property int lastOpen: -1
    onOpenAskedChanged: {
        if (lastOpen >= 0 && openAsked !== lastOpen && openAsked > 0)
            show();
        lastOpen = openAsked;
    }
    Component.onCompleted: lastOpen = openAsked
}
