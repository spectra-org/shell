import Quickshell
import Quickshell.Hyprland
import QtQuick
import "bar"

// Prints which windows the bar puts on which workspace, as
// "BARWS <id>:<address> ..." (sorted; addresses without 0x) on every
// change, so hyprsplit.sh can compare it with `hyprctl clients`. Uses
// the bar's own Workspaces model (hyprsplit.sh copies shell/modules/bar
// next to it as bar/), and the slots of each monitor's bar as "BARSLOTS"
// (bar-monitors.sh). Run in the nested Hyprland only.
ShellRoot {
    id: root

    Workspaces {
        id: bar
        monitorName: Hyprland.monitors.values[0]?.name ?? ""
    }

    property string last: ""

    // One bar model per monitor, for "BARSLOTS <monitor>=<id>,<id> ..."
    // (the slots each bar shows; bar-monitors.sh reads them).
    Variants {
        id: bars
        model: Hyprland.monitors.values.map(m => m.name)

        Workspaces {
            required property string modelData
            monitorName: modelData
        }
    }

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
            for (const ws of Hyprland.workspaces.values) {
                if (ws.id <= 0)
                    continue;
                for (const t of bar.windows(ws))
                    pairs.push(ws.id + ":" + t.address);
            }
            const line = pairs.sort().join(" ");
            if (line !== root.last) {
                root.last = line;
                console.log("BARWS " + line);
            }
            const slots = bars.instances.map(b => b.monitorName + "=" + b.slots.map(s => s.id).join(",")).sort().join(" ");
            if (slots !== root.lastSlots) {
                root.lastSlots = slots;
                console.log("BARSLOTS " + slots);
            }
        }
    }
}
