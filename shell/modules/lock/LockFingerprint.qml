import Quickshell
import Quickshell.Services.Pam
import QtQuick

// The lock's finger: a PAM conversation (pam_fprintd, PAM file
// spectra-lock-fingerprint) beside the password one, run while `wanted`.
// Data only. pam_fprintd retries a no-match itself (max-tries=3: then
// MaxTries, "locked-out" until the next lock or wake) and ends after 30 s
// without a finger (Error after a prompt: started again, at most `restMax`
// times in a row, then it rests until poke()). An Error before any prompt
// means no reader, no finger or a busy device (a reader not resumed yet after
// a wake): tried `failMax` times with a doubling pause from 250 ms ("retrying"), then "unavailable" until the next lock, wake
// or `rearm`. Every start waits for a timer, so nothing loops. Aborted the
// moment it is not wanted.
// Pattern after Caelestia's lock (modules/lock/Pam.qml, GPL-3.0).
Scope {
    id: root

    // Set by Lock: the lock is up and the finger may run (not unlocking,
    // not in the keyring step).
    property bool wanted: false
    // The lid is closed or the machine is going to sleep: aborted meanwhile, and
    // waking starts every limit over.
    property bool asleep: false
    // The daemon's reader: "available" or "unknown" may run.
    property string reader: "off"
    property string configDirectory: ""
    // The daemon's view of the reader's signals (state.lock_fingerprint).
    property bool fingerPresent: false
    property int noMatches: 0
    // Grows when the daemon found the reader again (after a wake, a restart
    // of fprintd or a lost reader): every limit starts over.
    property int rearm: 0

    // "off" (not asked for), "idle" (resting, or between conversations),
    // "starting" (a conversation started, no prompt yet; `slow` after 1 s),
    // "waiting" (the reader waits for a finger), "reading" (a finger is on
    // it), "no-match" (a try used; still waiting), "retry" (an unusable
    // scan: fprintd's hint in `message`), "locked-out" (no tries left: the
    // password only, until the next lock or wake), "retrying" (no reader
    // answered; trying again after a pause) or "unavailable" (no reader or
    // finger after all).
    property string status: "off"
    // Still "starting" after `slowAfter` ms (the slot then says so).
    property bool slow: false
    property int slowAfter: 1000
    // fprintd's own text for the last prompt or hint.
    property string message: ""
    // Tries left in this conversation (pam_fprintd's max-tries).
    readonly property int maxTries: 3
    readonly property int triesLeft: Math.max(0, maxTries - (noMatches - baseMatches))

    signal matched

    // A resumed reader is mostly back within a second, a re-plugged one can
    // take seconds: the pauses double from 250 ms up to `failPauseMax`
    // (about 30 s in all).
    readonly property int failMax: 8
    readonly property int restMax: 10
    // Pauses before a new conversation (ms); the probe shortens them.
    property int failPause: 250
    property int failPauseMax: 16000
    property int restartPause: 500
    // A conversation with no prompt after `promptWait` ms, or still running
    // `talkWait` ms after its last message (pam_fprintd gives up after 30 s), is stuck
    // (seen: a forked PAM process that never answers): aborted and counted
    // as a failure.
    property int promptWait: 10000
    property int talkWait: 45000
    // A match within `freshAfter` ms of the reader's first prompt after a
    // lock, a wake or a re-arm is dropped and the reader asked again: a reader
    // in the power button keeps the press that woke the machine and matches it
    // at once (a resume from hibernate needs that press). `firstPromptAt`: -1
    // off, 0 armed until the first prompt, else that prompt's time.
    property int freshAfter: 1500
    property double firstPromptAt: -1
    property int dropped: 0
    signal droppedMatch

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
    onRearmChanged: reset()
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
        firstPromptAt = 0;
        fails = 0;
        timeouts = 0;
        resting = false;
        blocked = "";
        // Not shown on until the next prompt says otherwise.
        if (status === "locked-out" || status === "unavailable")
            status = "idle";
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
        watchdog.stop();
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
        // A retry keeps its text until the reader answers.
        if (status !== "retrying")
            status = "starting";
        pam.configDirectory = configDirectory;
        if (!pam.start()) {
            giveUp("unavailable");
            return;
        }
        watchdog.interval = promptWait;
        watchdog.restart();
    }

    function giveUp(s: string) {
        blocked = s;
        message = "";
        sync();
    }

    onStatusChanged: if (status !== "starting")
        slow = false

    Timer {
        interval: root.slowAfter
        running: root.status === "starting"
        onTriggered: root.slow = true
    }

    Timer {
        id: startTimer
        repeat: false
        onTriggered: root.begin()
    }

    Timer {
        id: watchdog
        repeat: false
        onTriggered: {
            console.warn("spectra: fingerprint PAM stuck; starting it again");
            pam.abort();
            root.ended(root.prompted ? PamResult.Error : PamResult.Failed);
        }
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
            // Each prompt is a new try with fprintd's own 30 s.
            watchdog.interval = root.talkWait;
            watchdog.restart();
            root.prompted = true;
            if (root.firstPromptAt === 0)
                root.firstPromptAt = Date.now();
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

        onCompleted: result => root.ended(result)

        onError: err => console.warn("spectra: fingerprint pam error: " + PamError.toString(err))
    }

    // A conversation ended (or was stuck and aborted).
    function ended(result) {
        watchdog.stop();
        if (!allowed)
            return;
        holdTimer.stop();
        if (result === PamResult.Success) {
            if (firstPromptAt >= 0 && (firstPromptAt === 0 || Date.now() - firstPromptAt < freshAfter)) {
                if (firstPromptAt === 0)
                    firstPromptAt = Date.now();
                dropped++;
                droppedMatch();
                status = "starting";
                message = "";
                later(restartPause);
                return;
            }
            status = "idle";
            message = "";
            matched();
        } else if (result === PamResult.MaxTries) {
            giveUp("locked-out");
        } else if (result === PamResult.Error && prompted) {
            // No finger within the timeout (or the reader went away).
            timeouts++;
            if (timeouts >= restMax) {
                status = "idle";
                resting = true;
            } else {
                // Straight on: the glyph stays.
                status = "starting";
                later(restartPause);
            }
        } else {
            fails++;
            if (fails >= failMax) {
                giveUp("unavailable");
            } else {
                status = "retrying";
                later(Math.min(failPause * Math.pow(2, fails - 1), failPauseMax));
            }
        }
    }
}
