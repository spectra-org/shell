import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.modules.bar
import "nodes/workspaces" as WsNode
import "nodes/workspaces/slots.js" as Slots

// Prints which windows the bar puts on which workspace, as
// "BARWS <id>:<address> ..." (sorted; addresses without 0x) on every
// change, so hyprsplit.sh can compare it with `hyprctl clients`: the
// grouping the workspaces node publishes (Toplevels), and the slots of
// each monitor's bar as "BARSLOTS" (bar-monitors.sh) from the node's state
// and slots.js, as the bar's view does (barprobe.sh). Run in the nested
// Hyprland only.
ShellRoot {
    id: root

    WsNode.Node {
        id: ws
    }

    property string last: ""
    property string lastSlots: ""

    // Asks Hyprland for its windows like the desktop widgets' placement
    // (and the sharing frame) do while they follow windows: every 100 ms.
    // Those answers race the move events.
    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: Hyprland.refreshToplevels()
    }

    Timer {
        interval: 100
        running: true
        repeat: true
        onTriggered: {
            const pairs = [];
            for (const w of Hyprland.workspaces.values) {
                if (w.id <= 0)
                    continue;
                for (const t of Toplevels.on(w))
                    pairs.push(w.id + ":" + t.address);
            }
            const line = pairs.sort().join(" ");
            if (line !== root.last) {
                root.last = line;
                console.log("BARWS " + line);
            }
            const slots = ws.state.monitors.map(m => m.name + "=" + Slots.slots(ws.state, m.name, 5, 10).map(s => s.id).join(",")).sort().join(" ");
            if (slots !== root.lastSlots) {
                root.lastSlots = slots;
                console.log("BARSLOTS " + slots);
            }
        }
    }
}
