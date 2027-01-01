import Quickshell
import Quickshell.Hyprland
import QtQuick
import Spectra.Contracts
import qs.modules.bar

// workspaces@1 from Hyprland through Quickshell.Hyprland. The bar's shared
// Hyprland helpers come from the shell (qs.modules.bar, the same singletons
// the OSD and the plugin api use): Toplevels (each window's own workspace,
// not Quickshell's lists, which can keep a window that left), Specials (the
// open special workspace per monitor: Quickshell does not track it) and
// AppSymbols (a window's glyph). A window leaves as its app and glyph only:
// its title is read for the shell's own windows (class "spectra") to pick
// the glyph, and never published (009).
WorkspacesProvider {
    id: root

    node: "workspaces"

    function window(t: var): var {
        const app = t.wayland?.appId || t.lastIpcObject?.class || "";
        return {
            app: app,
            icon: AppSymbols.symbolForWindow(app, app === "spectra" ? t.title : ""),
            focused: t.activated ?? false
        };
    }

    state: ({
            monitors: Hyprland.monitors.values.map(m => ({
                        name: m.name,
                        active: Math.max(0, m.activeWorkspace?.id ?? 0),
                        special: Specials.byMonitor[m.name] ?? "",
                        focused: m.focused ?? false
                    })),
            workspaces: Hyprland.workspaces.values.map(w => ({
                        id: w.id,
                        name: w.name ?? "",
                        monitor: w.monitor?.name ?? "",
                        special: (w.name ?? "").startsWith("special:"),
                        urgent: w.urgent ?? false,
                        windows: Toplevels.on(w).map(root.window)
                    }))
        })

    // Seeds the open special workspace of each monitor once.
    readonly property Instantiator seeds: Instantiator {
        model: Hyprland.monitors
        delegate: QtObject {
            required property var modelData
            Component.onCompleted: Specials.seed(modelData)
        }
    }

    // For a double-quoted Lua string, like Quickshell's own activate().
    function lua(s: var): string {
        return String(s).replace(/\\/g, "\\\\").replace(/"/g, "\\\"");
    }

    function onMonitor(monitor: string, luaCmd: string, plainCmd: string): void {
        if (Hyprland.usingLua) {
            Hyprland.dispatch(`hl.dsp.focus({ monitor = "${lua(monitor)}" })`);
            Hyprland.dispatch(luaCmd);
        } else {
            Hyprland.dispatch(`focusmonitor ${monitor}`);
            Hyprland.dispatch(plainCmd);
        }
    }

    function known(monitor: string, reply: int): bool {
        if (Hyprland.monitors.values.some(m => m.name === monitor))
            return true;
        fail(reply, "no monitor " + monitor);
        return false;
    }

    onFocusRequested: (monitor, id, reply) => {
        if (id <= 0)
            return fail(reply, "not a regular workspace: " + id);
        const ws = Hyprland.workspaces.values.find(w => w.id === id);
        if (ws)
            ws.activate();
        else if (known(monitor, reply))
            onMonitor(monitor, `hl.dsp.focus({ workspace = "${id}" })`, `workspace ${id}`);
    }
    onScrollRequested: (monitor, steps, reply) => {
        if (steps === 0 || !known(monitor, reply))
            return;
        const rel = (steps > 0 ? "r+" : "r-") + Math.abs(steps);
        onMonitor(monitor, `hl.dsp.focus({ workspace = "${rel}" })`, `workspace ${rel}`);
    }
    onToggleSpecialRequested: (monitor, name, reply) => {
        const n = name || (Specials.byMonitor[monitor] ?? "");
        if (n === "")
            return fail(reply, "no special workspace open on " + monitor);
        if (known(monitor, reply))
            onMonitor(monitor, `hl.dsp.workspace.toggle_special("${lua(n)}")`, `togglespecialworkspace ${n}`);
    }
}
