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

    function ok(name, cond) {
        n++;
        if (!cond) {
            failed++;
            console.log("FINGER FAIL " + name + " (status " + f.status + ", seen " + seen.join(",") + ")");
        }
    }

    function use(name) {
        f.wanted = false;
        f.reader = "available";
        f.configDirectory = base + "/" + name;
        seen = [];
        matches = 0;
        f.reset();
        f.wanted = true;
    }

    LockFingerprint {
        id: f
        failPause: 100
        restartPause: 50
        onStatusChanged: root.seen = root.seen.concat([status])
        onMatched: root.matches++
    }

    // [ms to wait after, what to do then]
    readonly property var steps: [[0, () => {
                ok("not wanted: off", f.status === "off" && !f.running);
                use("match");
            }], [1500, () => {
                ok("a match is reported once", matches === 1);
                ok("the prompt showed as waiting", seen.includes("waiting"));
                ok("no conversation after a match", !f.running);
                use("deny");
            }], [1500, () => {
                ok("a failing stack gives up: unavailable", f.status === "unavailable" && f.fails === f.failMax);
                ok("no conversation once unavailable", !f.running);
                use("nomodule");
            }], [1500, () => {
                ok("no module: unavailable", f.status === "unavailable" && !f.running);
                use("timeout");
            }], [3000, () => {
                ok("timeouts restart, then rest", f.resting && f.timeouts === f.restMax && f.status === "idle" && !f.running);
                f.poke();
            }], [150, () => {
                ok("a poke starts it again", !f.resting && (f.running || f.timeouts > 0));
                use("hang");
            }], [800, () => {
                ok("a hung conversation waits", f.running && f.status === "waiting");
                f.fingerPresent = true;
                ok("a finger on the reader: reading", f.status === "reading");
                f.noMatches = f.noMatches + 1;
                ok("a no-match counts a try", f.status === "no-match" && f.triesLeft === f.maxTries - 1);
                f.fingerPresent = false;
                ok("the no-match stays a moment", f.status === "no-match");
            }], [2300, () => {
                ok("then waits again", f.running && f.status === "waiting");
                f.wanted = false;
                ok("unwanted: aborted at once", !f.running && f.status === "idle");
                f.reader = "unavailable";
                ok("reader unavailable shows so", f.status === "unavailable");
                f.reader = "off";
                ok("reader off shows off", f.status === "off");
                f.wanted = true;
            }], [300, () => {
                ok("reader off never starts", !f.running && f.status === "off");
            }]]

    Timer {
        id: next
        repeat: false
        onTriggered: {
            root.steps[root.step][1]();
            root.step++;
            if (root.step < root.steps.length) {
                interval = Math.max(root.steps[root.step][0], 1);
                restart();
            } else {
                console.log(root.failed === 0 ? "FINGER OK " + root.n : "FINGER DONE " + root.failed + " failed");
                Qt.quit();
            }
        }
    }

    Component.onCompleted: {
        next.interval = 1;
        next.start();
    }
}
