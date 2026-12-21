import Quickshell
import Quickshell.Hyprland
import QtQuick
import "bar"
import "bar/wsShape.js" as WsShape

// Prints what each monitor's bar shows with [bar.workspaces] only =
// "active", max_windows = 2, as "BARACTIVE <monitor>=<id>/<windows>/
// <focused>/<more> ..." on every change (bar-active.sh reads it). Uses the
// bar's own Workspaces model and wsShape.js (bar-active.sh copies
// shell/modules/bar next to it as bar/). Run in the nested Hyprland only.
ShellRoot {
    id: root

    Variants {
        id: bars
        model: Hyprland.monitors.values.map(m => m.name)

        Workspaces {
            required property string modelData
            monitorName: modelData
        }
    }

    property string last: ""

    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            const line = bars.instances.map(b => b.monitorName + "=" + WsShape.shape(b.slots, {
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
