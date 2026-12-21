pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../bar"

// What the plugin api (shell/plugin-api, 184) reads from Hyprland: the
// workspaces and windows, each window by its app class and glyph only.
// Titles are never handed on (009); Spectra's own windows (class
// "spectra") are told apart by title here, as the bar does, and only
// their glyph leaves. Data only.
//   workspaces: [{id, name, monitor, active, focused, special}]
//   windows:    [{id, class, icon, workspace, focused, floating, fullscreen}]
//   fake:       {workspaces, windows} shown instead of Hyprland's (gallery)
Singleton {
    id: root

    property var fake: null

    readonly property var workspaces: fake?.workspaces ?? Hyprland.workspaces.values.map(w => ({
                id: w.id,
                name: w.name,
                monitor: w.monitor?.name ?? "",
                active: w.active,
                focused: w.focused,
                special: w.id < 0
            }))

    readonly property var windows: {
        if (fake !== null)
            return fake.windows ?? [];
        const focused = Hyprland.activeToplevel;
        return Hyprland.toplevels.values.map(t => {
            const cls = t.wayland?.appId || t.lastIpcObject?.class || "";
            return {
                id: t.address,
                class: cls,
                icon: AppSymbols.symbolForWindow(cls, cls === "spectra" ? t.title : ""),
                workspace: t.workspace?.id ?? 0,
                focused: t === focused,
                floating: t.lastIpcObject?.floating ?? false,
                fullscreen: (t.lastIpcObject?.fullscreen ?? 0) > 0
            };
        });
    }
}
