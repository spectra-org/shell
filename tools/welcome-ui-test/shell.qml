import Quickshell
import QtQuick
import "shell/core"
import "shell/modules/welcome"

// The welcome's steps (173). The real Welcome module with its facts set by
// hand and Daemon.state faked (no daemon). Run with run.sh. Prints
// "WELCOME OK <n>" or "WELCOME FAIL ..." lines, then quits.
ShellRoot {
    id: root

    property int n: 0
    property int fails: 0

    function eq(name, got, want) {
        n++;
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g !== w) {
            fails++;
            console.log("WELCOME FAIL " + name + ": got " + g + " want " + w);
        }
    }

    function reset(state) {
        if (Welcome.open)
            Welcome.close();
        Daemon.state = state;
        Welcome.vault = {
            signedIn: false,
            unlocked: false
        };
        Welcome.apps = {};
        Welcome.room = {
            needed: true
        };
    }

    // Each entry runs, then the next one after `wait` ms.
    readonly property var script: [
        {
            wait: 50,
            run: () => {
                // The room step stops applying while it is open (the room
                // was picked): it stays, the walk goes on to the checks.
                root.reset({});
                Welcome.show();
            }
        },
        {
            wait: 50,
            run: () => {
                eq("room: open", Welcome.open, true);
                eq("room: steps at open", Welcome.steps, ["hello", "vault", "room", "checks", "done"]);
                Welcome.goTo("room");
                eq("room: on the room step", Welcome.index, 2);
                Welcome.room = {
                    needed: false
                };
            }
        },
        {
            wait: 50,
            run: () => {
                eq("room set: the step stays", Welcome.steps, ["hello", "vault", "room", "checks", "done"]);
                eq("room set: still on it", Welcome.current, "room");
                eq("room set: index kept (no jump to step 1)", Welcome.index, 2);
                eq("room set: still the current one", Welcome.mark("room"), "current");
                Welcome.next();
                eq("room set: Continue goes to the checks", Welcome.current, "checks");
                eq("room set: the room is done", Welcome.mark("room"), "done");
                // A step found later: appended before the checks, never inserted.
                Welcome.apps = {
                    music: true
                };
            }
        },
        {
            wait: 50,
            run: () => {
                eq("late step: appended before the checks", Welcome.steps, ["hello", "vault", "room", "music", "checks", "done"]);
                eq("late step: still on the checks", Welcome.current, "checks");
                eq("late step: index follows", Welcome.index, 4);
                // The vault goes away: its step stays, marked done.
                Welcome.vault = null;
            }
        },
        {
            wait: 50,
            run: () => {
                eq("vault gone: the step stays", Welcome.steps.includes("vault"), true);
                eq("vault gone: marked done", Welcome.mark("vault"), "done");
                // The reader: the steps wait for fprintd's answer.
                root.reset({
                    fingerprint: {
                        enable: true,
                        reader: "unknown",
                        fingers: []
                    }
                });
                Welcome.show();
            }
        },
        {
            wait: 200,
            run: () => {
                eq("reader: not open before the answer", Welcome.open, false);
                Daemon.state = {
                    fingerprint: {
                        enable: true,
                        reader: "ready",
                        fingers: []
                    }
                };
            }
        },
        {
            wait: 50,
            run: () => {
                eq("reader: open after the answer", Welcome.open, true);
                eq("reader: its step at open", Welcome.steps, ["hello", "vault", "room", "fingerprint", "checks", "done"]);
                // No answer: open after at most 1 s without the step ...
                root.reset({
                    fingerprint: {
                        enable: true,
                        reader: "unknown",
                        fingers: []
                    }
                });
                Welcome.show();
            }
        },
        {
            wait: 1200,
            run: () => {
                eq("no answer: open after 1 s", Welcome.open, true);
                eq("no answer: no fingerprint step", Welcome.steps, ["hello", "vault", "room", "checks", "done"]);
                Welcome.goTo("vault");
                Daemon.state = {
                    fingerprint: {
                        enable: true,
                        reader: "ready",
                        fingers: []
                    }
                };
            }
        },
        {
            wait: 50,
            run: () => {
                // ... and the late answer appends it.
                eq("late answer: appended", Welcome.steps, ["hello", "vault", "room", "fingerprint", "checks", "done"]);
                eq("late answer: still on the vault", Welcome.index, 1);
                Welcome.close();
            }
        }
    ]

    property int at: 0
    Timer {
        id: tick
        interval: 50
        running: true
        onTriggered: {
            const s = root.script[root.at];
            s.run();
            root.at++;
            if (root.at < root.script.length) {
                interval = root.script[root.at].wait;
                start();
            } else {
                console.log(root.fails === 0 ? "WELCOME OK " + root.n : "WELCOME FAIL " + root.fails + " of " + root.n);
                Qt.quit();
            }
        }
    }
}
