import Quickshell
import QtQuick
import "shell/core"
import "shell/modules/welcome"
import "shell/modules/network"
import "shell/designs/minimal/welcome"

// The welcome's steps and frame (173, WV1). The real Welcome module with its
// facts set by hand, Daemon.state and Wi-Fi faked (no daemon, no
// NetworkManager), the real WelcomeView in an off-screen window (run.sh).
// Prints "WELCOME OK <n>" or "WELCOME FAIL ..." lines, then quits.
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
        Welcome.net = null;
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
        },
        {
            wait: 50,
            run: () => {
                // Wired at open: the Wi-Fi step is passed by itself, both ways.
                root.reset({});
                Welcome.net = {
                    wired: true,
                    connected: false
                };
                Welcome.show();
            }
        },
        {
            wait: 50,
            run: () => {
                eq("wired: the Wi-Fi step listed", Welcome.steps.slice(0, 3), ["hello", "wifi", "vault"]);
                eq("wired: marked with why", [Welcome.mark("wifi"), Welcome.note("wifi")], ["auto", "Ethernet"]);
                Welcome.next();
                eq("wired: Continue goes past it", Welcome.current, "vault");
                Welcome.back();
                eq("wired: Back goes past it", Welcome.current, "hello");
                Welcome.skip();
                eq("wired: Skip goes past it", Welcome.current, "vault");
                eq("wired: not in what is left", Welcome.left().includes("wifi"), false);
                Welcome.close();
                // The frame: every step on a laptop's screen.
                root.reset({
                    welcome: {
                        checks: [],
                        checking: true
                    },
                    fingerprint: {
                        enable: true,
                        reader: "ready",
                        fingers: []
                    }
                });
                Wifi.fake = Object.assign({}, root.noNet);
                Welcome.net = {
                    wired: false,
                    connected: false
                };
                Welcome.apps = {
                    music: true
                };
                Welcome.show();
                win.visible = true;
            }
        },
        {
            wait: 200,
            run: () => {
                eq("frame: the steps", Welcome.steps, ["hello", "wifi", "vault", "music", "room", "fingerprint", "checks", "done"]);
                root.first = root.places();
                eq("frame: the card's size", [root.first.card[2], root.first.card[3]], [960, 600]);
                eq("frame: centred", [root.first.card[0], root.first.card[1]], [288, 180]);
                eq("frame: the main button's width", root.first.main[2], 184);
                eq("frame: Back drawn, disabled on the first step", [root.first.back[3], root.first.back[4]], [true, false]);
                root.walk = Welcome.steps.slice(1);
            }
        }
    ]

    // The pieces' places: [x, y, width, visible, enabled] in the window.
    property var first: null
    property var walk: []
    function find(item, name) {
        if (item.objectName === name)
            return item;
        for (const c of item.children ?? []) {
            const f = find(c, name);
            if (f)
                return f;
        }
        return null;
    }
    function place(item) {
        const p = item.mapToItem(view, 0, 0);
        return [Math.round(p.x), Math.round(p.y), Math.round(item.width), item.visible, item.enabled];
    }
    function places() {
        const c = view.card;
        return {
            card: [Math.round(c.x), Math.round(c.y), Math.round(c.width), Math.round(c.height)],
            back: place(find(c, "panel-back")),
            skip: place(find(c, "panel-skip")).slice(0, 3),
            main: place(find(c, "panel-main")).slice(0, 3)
        };
    }
    readonly property var noNet: ({
            present: true,
            enabled: true,
            hardware: true,
            connectivity: "none",
            wired: null,
            scanning: false,
            current: null,
            networks: [],
            failed: null
        })

    // Each other step: the card, Back, Skip's slot and the main button stay.
    Timer {
        id: walker
        interval: 100
        repeat: true
        running: root.walk.length > 0
        property string at: ""
        onTriggered: {
            if (at !== "") {
                const p = root.places();
                eq("frame " + at + ": the card stays", p.card, root.first.card);
                eq("frame " + at + ": Back stays, enabled", p.back, [root.first.back[0], root.first.back[1], root.first.back[2], true, true]);
                eq("frame " + at + ": Skip's slot stays", p.skip, root.first.skip);
                eq("frame " + at + ": the main button stays", p.main, root.first.main);
                root.walk = root.walk.slice(1);
            }
            at = root.walk[0] ?? "";
            if (at === "") {
                root.small();
                return;
            }
            Welcome.goTo(at);
        }
    }
    // A small screen: the card shrinks to it, never grows.
    function small() {
        view.width = 900;
        view.height = 560;
        Qt.callLater(() => {
            const p = root.places();
            eq("small: shrunk to the screen", [p.card[2], p.card[3]], [900 - 64, 560 - 64]);
            Welcome.close();
            Wifi.fake = null;
            console.log(root.fails === 0 ? "WELCOME OK " + root.n : "WELCOME FAIL " + root.fails + " of " + root.n);
            Qt.quit();
        });
    }

    FloatingWindow {
        id: win
        visible: false
        implicitWidth: 1536
        implicitHeight: 960

        WelcomeView {
            id: view
            width: 1536
            height: 960
        }
    }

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
            }
        }
    }
}
