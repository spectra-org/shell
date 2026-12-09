import Quickshell
import Quickshell.Services.Pam
import QtQuick

// The lock's finger: a PAM conversation (pam_fprintd, PAM file
// spectra-lock-fingerprint) beside the password one, run while `wanted`.
// Data only. pam_fprintd retries a no-match itself (max-tries=3: then
// MaxTries, "locked-out" until the next lock or wake) and ends after 30 s
// without a finger (Error after a prompt: started again, at most `restMax`
// times in a row, then it rests until poke()). An Error before any prompt
// means no reader, no finger or a busy device: tried `failMax` times with a
// growing pause, then "unavailable" until the next lock. Every start waits
// for a timer, so nothing loops. Aborted the moment it is not wanted.
// Pattern after Caelestia's lock (modules/lock/Pam.qml, GPL-3.0).
Scope {
    id: root

    // Set by Lock: the lock is up and the finger may run (not unlocking,
    // not in the keyring step).
    property bool wanted: false
    // The lid is closed or the screens are off: aborted meanwhile, and
    // waking starts every limit over.
    property bool asleep: false
    // The daemon's reader: "available" or "unknown" may run.
    property string reader: "off"
    property string configDirectory: ""
    // The daemon's view of the reader's signals (state.lock_fingerprint).
    property bool fingerPresent: false
    property int noMatches: 0

    // "off" (not asked for), "idle" (resting, or between conversations),
    // "waiting" (the reader waits for a finger), "reading" (a finger is on
    // it), "no-match" (a try used; still waiting), "retry" (an unusable
    // scan: fprintd's hint in `message`), "locked-out" (no tries left: the
    // password only, until the next lock or wake) or "unavailable" (no
    // reader or finger after all).
    property string status: "off"
    // fprintd's own text for the last prompt or hint.
    property string message: ""
    // Tries left in this conversation (pam_fprintd's max-tries).
    readonly property int maxTries: 3
    readonly property int triesLeft: Math.max(0, maxTries - (noMatches - baseMatches))

    signal matched

    readonly property int failMax: 3
    readonly property int restMax: 10
    // Pauses before a new conversation (ms); the probe shortens them.
    property int failPause: 2000
    property int restartPause: 500

    property int fails: 0
    property int timeouts: 0
    property bool resting: false
    property bool prompted: false
    property int baseMatches: 0
    // What PAM taught during this lock: "" or "locked-out"/"unavailable".
    property string blocked: ""

    readonly property bool allowed: wanted && !asleep && (reader === "available" || reader === "unknown")
    readonly property bool running: pam.active

    onAllowedChanged: sync()
    onReaderChanged: sync()
    onAsleepChanged: if (!asleep)
        reset()
    Component.onCompleted: sync()

    onFingerPresentChanged: shown()
    onNoMatchesChanged: {
        if (pam.active && noMatches !== baseMatches) {
            status = "no-match";
            holdTimer.restart();
        }
    }

    // A new lock: every limit starts over.
    function reset() {
        fails = 0;
        timeouts = 0;
        resting = false;
        blocked = "";
        sync();
    }

    // A key or the pointer on the lock: a resting reader starts again.
    function poke() {
        if (!resting)
            return;
        resting = false;
        timeouts = 0;
        sync();
    }

    function stop() {
        startTimer.stop();
        holdTimer.stop();
        if (pam.active)
            pam.abort();
    }

    function sync() {
        if (blocked !== "" || !allowed || resting)
            stop();
        if (reader === "off")
            status = "off";
        else if (reader === "unavailable")
            status = "unavailable";
        else if (blocked !== "")
            status = blocked;
        else if (!allowed || resting)
            status = "idle";
        else if (!pam.active && !startTimer.running)
            later(0);
    }

    // Waiting or reading, unless a no-match or hint is still shown.
    function shown() {
        if (!pam.active || holdTimer.running || !prompted)
            return;
        status = fingerPresent ? "reading" : "waiting";
    }

    function later(ms: int) {
        startTimer.interval = Math.max(ms, 50);
        startTimer.restart();
    }

    function begin() {
        if (!allowed || resting || blocked !== "" || pam.active)
            return;
        prompted = false;
        baseMatches = noMatches;
        pam.configDirectory = configDirectory;
        if (!pam.start())
            giveUp("unavailable");
    }

    function giveUp(s: string) {
        blocked = s;
        message = "";
        sync();
    }

    Timer {
        id: startTimer
        repeat: false
        onTriggered: root.begin()
    }

    // A no-match or hint stays shown a moment; fprintd prompts again at once.
    Timer {
        id: holdTimer
        interval: 2000
        onTriggered: root.shown()
    }

    PamContext {
        id: pam
        config: "spectra-lock-fingerprint"

        onPamMessage: {
            if (pam.responseRequired) {
                // pam_fprintd asks nothing; a prompt is a stack we don't know.
                console.warn("spectra: fingerprint PAM asked for input; stopping it");
                root.giveUp("unavailable");
                return;
            }
            root.prompted = true;
            root.fails = 0;
            if (pam.messageIsError) {
                // The daemon's no-match count tells a no-match from a hint;
                // a hint never replaces a no-match still shown.
                if (root.status === "no-match" && holdTimer.running)
                    return;
                root.status = "retry";
                root.message = pam.message;
                holdTimer.restart();
            } else {
                root.message = pam.message;
                root.shown();
            }
        }

        onCompleted: result => {
            if (!root.allowed)
                return;
            holdTimer.stop();
            if (result === PamResult.Success) {
                root.status = "idle";
                root.message = "";
                root.matched();
            } else if (result === PamResult.MaxTries) {
                root.giveUp("locked-out");
            } else if (result === PamResult.Error && root.prompted) {
                // No finger within the timeout (or the reader went away).
                root.timeouts++;
                root.status = "idle";
                if (root.timeouts >= root.restMax)
                    root.resting = true;
                else
                    root.later(root.restartPause);
            } else {
                root.fails++;
                root.status = "idle";
                if (root.fails >= root.failMax)
                    root.giveUp("unavailable");
                else
                    root.later(root.failPause * root.fails);
            }
        }

        onError: err => console.warn("spectra: fingerprint pam error: " + PamError.toString(err))
    }
}
