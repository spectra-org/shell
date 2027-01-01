pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick

// The open special workspace per monitor (bare name, "" when closed), for
// the workspaces node and the OSD. A singleton, so a restarted node keeps
// it: Quickshell does not track activespecial and `lastIpcObject` is not
// refreshed on it.
Singleton {
    id: root

    // {monitorName: name}
    property var byMonitor: ({})

    function bare(name) {
        return (name ?? "").replace(/^special:/, "");
    }

    function set(monitorName, name) {
        const next = Object.assign({}, byMonitor);
        next[monitorName] = bare(name);
        byMonitor = next;
    }

    // First use only: later values come from activespecial events.
    function seed(monitor) {
        if (monitor && !(monitor.name in byMonitor))
            set(monitor.name, monitor.lastIpcObject?.specialWorkspace?.name);
    }

    // Forget monitors that are gone, so a replug seeds again.
    function prune(monitors) {
        const live = new Set(monitors.map(m => m.name));
        const gone = Object.keys(byMonitor).filter(n => !live.has(n));
        if (gone.length === 0)
            return;
        const next = Object.assign({}, byMonitor);
        for (const n of gone)
            delete next[n];
        byMonitor = next;
    }

    Connections {
        target: Hyprland.monitors

        function onValuesChanged() {
            root.prune(Hyprland.monitors.values);
        }
    }

    // data is "<wsname>,<monitor>"; an empty name means closed.
    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name !== "activespecial")
                return;
            const data = event.data;
            const comma = data.lastIndexOf(",");
            if (comma >= 0)
                root.set(data.slice(comma + 1), data.slice(0, comma));
        }
    }
}
