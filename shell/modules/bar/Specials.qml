pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick

// The open special workspace per monitor (bare name, "" when closed), and
// the glyph per special workspace name. The open one lives here, not
// in Workspaces, so a rebuilt bar keeps it: Quickshell does not track
// activespecial and `lastIpcObject` is not refreshed on it.
Singleton {
    id: root

    // {monitorName: name}
    property var byMonitor: ({})

    // Built-in glyphs per bare special workspace name (like Caelestia's).
    readonly property var builtinIcons: ({
            special: "star",
            magic: "auto_awesome",
            communication: "forum",
            chat: "forum",
            music: "music_note",
            todo: "checklist",
            sysmon: "monitor_heart"
        })

    // {icon, letter}: the configured glyph, else a built-in one, else
    // (icon "") the name's first letter in upper case.
    function glyph(name, icons) {
        const own = (map, key) => map && Object.prototype.hasOwnProperty.call(map, key) ? String(map[key]) : "";
        const icon = own(icons, name) || own(builtinIcons, name);
        return {
            icon: icon,
            letter: icon === "" ? (name ?? "").charAt(0).toUpperCase() : ""
        };
    }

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
