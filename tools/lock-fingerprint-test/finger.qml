import Quickshell
import QtQuick

// LockFingerprint against stand-in PAM stacks (run.sh writes them, one
// folder per case under FINGER_PAM). Prints "FINGER FAIL ..." lines, then
// "FINGER OK <n>" when all held, and quits.
ShellRoot {
    id: root

    readonly property string base: Quickshell.env("FINGER_PAM") ?? ""
    property int n: 0
    property int failed: 0
    property var seen: []
    property int matches: 0
    property int step: 0
    property double usedAt: 0

    function ok(name, cond) {
        n++;
        if (!cond) {
            failed++;
            console.log("FINGER FAIL " + name + " (status " + f.status + ", seen " + seen.join(",") + ", timeouts " + f.timeouts + ", fails " + f.fails + ", resting " + f.resting + ")");
        }
    }

    function use(name) {
        f.wanted = false;
        f.reader = "available";
        f.configDirectory = base + "/" + name;
        seen = [];
        matches = 0;
        usedAt = Date.now();
        f.reset();
        f.wanted = true;
    }

    LockFingerprint {
        id: f
        failPause: 100
        restartPause: 50
        promptWait: 3000
        onStatusChanged: root.seen = root.seen.concat([status])
        onMatched: root.matches++
    }

    // [what to wait for (polled, at most `limit` or the third value in ms),
    //  what to check and do then]
    readonly property var steps: [[() => true, () => {
                ok("not wanted: off", f.status === "off" && !f.running);
                // A power-button reader matches the press that woke the machine at once.
                use("match");
            }], [() => false, () => {
                ok("a match right after the first prompt is dropped", matches === 0 && f.dropped > 0);
                ok("dropped: it waits on, no try or failure counted", f.blocked === "" && f.fails === 0 && f.timeouts === 0 && f.status !== "unavailable");
            }, 1000], [() => matches === 1, () => {
                ok("after freshAfter a match counts", matches === 1 && Date.now() - usedAt >= f.freshAfter);
                f.asleep = true;
                f.asleep = false;
                root.usedAt = Date.now();
                root.matches = 0;
            }, 4000], [() => false, () => {
                ok("a wake arms it again", matches === 0);
                f.freshAfter = 0;
                use("match");
            }, 800], [() => matches === 1, () => {
                ok("a match is reported once", matches === 1);
                ok("the prompt showed as waiting", seen.includes("waiting"));
                ok("no conversation after a match", !f.running);
                use("deny");
            }], [() => f.status === "unavailable", () => {
                ok("a failing stack gives up: unavailable", f.status === "unavailable" && f.fails === f.failMax);
                ok("it said retrying meanwhile", seen.includes("retrying"));
                f.rearm = f.rearm + 1;
                ok("a rearm starts it over", f.status !== "unavailable" && f.fails === 0);
                ok("no conversation once unavailable", !f.running);
                use("nomodule");
            }], [() => f.status === "unavailable", () => {
                ok("no module: unavailable", f.status === "unavailable" && !f.running);
                use("stuck");
            }, 30000], [() => f.status === "unavailable", () => {
                ok("a conversation stuck before its prompt is aborted, then unavailable", f.status === "unavailable" && !f.running && f.fails === f.failMax);
                use("timeout");
            }, 40000], [() => f.resting, () => {
                ok("timeouts restart, then rest", f.resting && f.timeouts === f.restMax && f.status === "idle" && !f.running);
                f.poke();
            }], [() => f.running || f.timeouts > 0, () => {
                ok("a poke starts it again", !f.resting && (f.running || f.timeouts > 0));
                use("hang");
            }], [() => f.running && f.status === "waiting", () => {
                ok("a hung conversation waits", f.running && f.status === "waiting");
                ok("starting before its prompt", seen.lastIndexOf("starting") >= 0 && seen.lastIndexOf("starting") < seen.lastIndexOf("waiting"));
                f.fingerPresent = true;
                ok("a finger on the reader: reading", f.status === "reading");
                f.noMatches = f.noMatches + 1;
                ok("a no-match counts a try", f.status === "no-match" && f.triesLeft === f.maxTries - 1);
                f.fingerPresent = false;
                ok("the no-match stays a moment", f.status === "no-match");
            }], [() => f.status === "waiting", () => {
                ok("then waits again", f.running && f.status === "waiting");
                f.wanted = false;
                ok("unwanted: aborted at once", !f.running && f.status === "idle");
                f.reader = "unavailable";
                ok("reader unavailable shows so", f.status === "unavailable");
                f.reader = "off";
                ok("reader off shows off", f.status === "off");
                f.wanted = true;
            }], [() => false, () => {
                ok("reader off never starts", !f.running && f.status === "off");
            }, 300]]

    // Polls the step's condition every 50 ms; after `limit` ms it checks anyway.
    readonly property int limit: 15000
    property int waited: 0

    Timer {
        id: next
        interval: 50
        repeat: true
        onTriggered: {
            const s = root.steps[root.step];
            root.waited += interval;
            if (!s[0]() && root.waited < (s[2] ?? root.limit))
                return;
            root.waited = 0;
            s[1]();
            root.step++;
            if (root.step >= root.steps.length) {
                stop();
                console.log(root.failed === 0 ? "FINGER OK " + root.n : "FINGER DONE " + root.failed + " failed");
                Qt.quit();
            }
        }
    }

    Component.onCompleted: next.start()
}
