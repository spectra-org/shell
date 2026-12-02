import Quickshell
import QtQuick
import "shell/core"
import "shell/modules/launcher"

// The calculator through the real daemon: typed one character at a
// time as the field does (the text, so any keyboard layout: "=" is Shift+0
// on a German one), the shell's Daemon client, the daemon's `calc` reply;
// then the SUPER tap (`launcher_tap` → `launcher_toggle`).
// run.sh starts the daemon (temp socket, fake Hyprland, no system bus).
// Prints "LAUNCHER E2E OK <n>" or "LAUNCHER E2E FAIL ...".
ShellRoot {
    id: root

    property int n: 0
    property int fails: 0
    property var steps: []

    function eq(name, got, want) {
        n++;
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g !== w) {
            fails++;
            console.log("LAUNCHER E2E FAIL " + name + ": got " + g + " want " + w);
        }
    }

    function type(text) {
        Launcher.query = "";
        for (let i = 1; i <= text.length; i++)
            Launcher.query = text.slice(0, i);
    }

    // A step types its text, or runs its function (the SUPER tap steps).
    function act(a) {
        if (typeof a === "function")
            a();
        else
            type(a);
    }

    // Each step: type, wait for the reply, check.
    readonly property var plan: [["=2+2", () => eq("forced", Launcher.results.map(r => r.name), ["= 4"])], ["=100+10%", () => eq("percent", Launcher.results.map(r => r.name), ["= 110"])], ["=1/0", () => eq("forced error", Launcher.results.map(r => r.name), ["division by zero"])], ["2*3", () => eq("inline in apps", Launcher.results[0]?.name, "= 6")], ["firefox", () => eq("no row for words", Launcher.results.some(r => r.kind === "calc"), false)], [">", () => eq("commands from the daemon", Launcher.results.some(r => r.id === "cmd:power.shutdown"), true)], [() => {
                Launcher.hide();
                Launcher.tap("down");
                Launcher.tap("up");
            }, () => eq("a SUPER tap opens", Launcher.open, true)], [() => {
                Launcher.tap("down");
                Launcher.tap("interrupt");
                Launcher.tap("up");
            }, () => eq("an interrupted tap does nothing", Launcher.open, true)], [() => {
                Launcher.tap("down");
                Launcher.tap("up");
            }, () => eq("the next tap closes", Launcher.open, false)]]
    property int step: -1

    Timer {
        id: tick
        interval: 400
        repeat: true
        running: true
        property int waited: 0
        onTriggered: {
            if (root.step < 0) {
                if (!Daemon.connected || Daemon.state === null) {
                    if (++waited > 40) {
                        console.log("LAUNCHER E2E FAIL no daemon");
                        Qt.exit(1);
                    }
                    return;
                }
                Launcher.show();
                root.step = 0;
                root.act(root.plan[0][0]);
                return;
            }
            root.plan[root.step][1]();
            root.step++;
            if (root.step >= root.plan.length) {
                Launcher.hide();
                console.log(root.fails === 0 ? "LAUNCHER E2E OK " + root.n : "LAUNCHER E2E FAIL " + root.fails + " of " + root.n);
                Qt.exit(root.fails === 0 ? 0 : 1);
                return;
            }
            root.act(root.plan[root.step][0]);
        }
    }
}
