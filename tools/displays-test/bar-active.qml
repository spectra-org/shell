import Quickshell
import Quickshell.Hyprland
import QtQuick
import "nodes/workspaces" as WsNode
import "nodes/workspaces/slots.js" as Slots

// Prints what each monitor's bar shows with [bar.workspaces] only =
// "active", max_windows = 2, as "BARACTIVE <monitor>=<id>/<windows>/
// <focused>/<more> ..." on every change (bar-active.sh reads it). Uses the
// workspaces node's state and slots.js, as the bar's view does
// (barprobe.sh). Run in the nested Hyprland only.
ShellRoot {
    id: root

    WsNode.Node {
        id: ws
    }

    property string last: ""

    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            const line = ws.state.monitors.map(m => m.name + "=" + Slots.shape(Slots.slots(ws.state, m.name, 5, 10), {
                    only: "active",
                    max_windows: 2
                }).map(s => s.id + "/" + s.symbols.length + "/" + s.focused + "/" + s.more).join(",")).sort().join(" ");
            if (line !== root.last) {
                root.last = line;
                console.log("BARACTIVE " + line);
            }
        }
    }
}
