import Quickshell
import Quickshell.Hyprland
import QtQuick

// Workspace slots for one monitor's bar. Data only, no visuals.
Scope {
    id: root

    property string monitorName: ""
    property int shown: 5
    // 0: show the monitor's existing workspaces. N > 0: show the block of N ids
    // around the monitor's active workspace (1..N, N+1..2N, ...).
    property int perMonitor: 10
    // A block slot whose workspace sits on another monitor is left out:
    // plain Hyprland numbers workspaces across all monitors.
    function elsewhere(ws) {
        return !!ws?.monitor && ws.monitor.name !== monitorName;
    }

    readonly property var monitor: Hyprland.monitors.values.find(m => m.name === monitorName) ?? null
    readonly property int activeId: Math.max(0, monitor?.activeWorkspace?.id ?? 0)
    // Regular workspaces only; specials have negative ids.
    readonly property var regular: Hyprland.workspaces.values.filter(w => w.id > 0)

    // The windows on a workspace, in the order they opened (Toplevels: not
    // Quickshell's per-workspace list, which can keep a window that left).
    function windows(ws) {
        return Toplevels.on(ws);
    }

    function occupied(ws) {
        return windows(ws).length > 0;
    }

    // One glyph name per window, in window order. App id from the Wayland
    // toplevel, else Hyprland's class. The title is read only for the
    // shell's own windows (class "spectra"), to tell Spectra Music from
    // Spectra Home; other windows' titles are never read.
    // The index of the focused window among a workspace's windows, or -1
    // (keyboard focus: on the other monitors none is).
    function focusedIndex(ws) {
        return windows(ws).findIndex(t => t.activated);
    }

    function symbols(ws) {
        return windows(ws).map(t => {
            const id = t.wayland?.appId || t.lastIpcObject?.class || "";
            return AppSymbols.symbolForWindow(id, id === "spectra" ? t.title : "");
        });
    }

    // [{id, label, active, occupied, symbols: [string], focused: index or -1}]
    readonly property var slots: {
        if (perMonitor > 0) {
            const base = activeId > 0 ? Math.floor((activeId - 1) / perMonitor) * perMonitor : 0;
            const byId = new Map(regular.filter(w => w.id > base && w.id <= base + perMonitor).map(w => [w.id, w]));
            let highest = activeId > 0 ? activeId - base : 0;
            for (const [id, ws] of byId) {
                if (occupied(ws) && !elsewhere(ws))
                    highest = Math.max(highest, id - base);
            }
            const n = Math.min(perMonitor, Math.max(shown, highest));
            const out = [];
            for (let i = 1; i <= n; i++) {
                const ws = byId.get(base + i) ?? null;
                if (elsewhere(ws))
                    continue;
                out.push({
                    id: base + i,
                    label: String(i),
                    active: base + i === activeId,
                    occupied: occupied(ws),
                    symbols: symbols(ws),
                    focused: focusedIndex(ws)
                });
            }
            return out;
        }
        return regular.filter(w => w.monitor?.name === monitorName).sort((a, b) => a.id - b.id).map(w => ({
                    id: w.id,
                    label: w.name,
                    active: w.id === activeId,
                    occupied: occupied(w),
                    symbols: symbols(w),
                    focused: focusedIndex(w)
                }));
    }

    // The open special workspace on this monitor, without "special:", or "".
    readonly property string special: Specials.byMonitor[monitorName] ?? ""

    // [{name, symbols: [string]}]: every special workspace Hyprland lists
    // by bare name; the open one too while Hyprland has not listed it
    // yet. Matched by name: Hyprland 0.57 gives specials no id (Quickshell: -1).
    readonly property var specials: {
        const byName = new Map();
        for (const w of Hyprland.workspaces.values) {
            const n = w.name ?? "";
            if (n.startsWith("special:"))
                byName.set(Specials.bare(n), w);
        }
        if (special !== "" && !byName.has(special))
            byName.set(special, null);
        return [...byName.keys()].sort().map(n => ({
                    name: n,
                    symbols: symbols(byName.get(n))
                }));
    }

    onMonitorChanged: Specials.seed(monitor)
    Component.onCompleted: Specials.seed(monitor)

    // For a double-quoted Lua string, like Quickshell's own activate().
    function lua(s) {
        return String(s).replace(/\\/g, "\\\\").replace(/"/g, "\\\"");
    }

    function activate(slot) {
        const ws = regular.find(w => w.id === slot.id);
        if (ws) {
            ws.activate();
        } else if (Hyprland.usingLua) {
            Hyprland.dispatch(`hl.dsp.focus({ monitor = "${lua(monitorName)}" })`);
            Hyprland.dispatch(`hl.dsp.focus({ workspace = "${slot.id}" })`);
        } else {
            Hyprland.dispatch(`focusmonitor ${monitorName}`);
            Hyprland.dispatch(`workspace ${slot.id}`);
        }
    }

    // Toggles the named special workspace on this monitor; no name:
    // the open one.
    function toggleSpecial(name) {
        const n = name || special;
        if (n === "")
            return;
        if (Hyprland.usingLua) {
            Hyprland.dispatch(`hl.dsp.focus({ monitor = "${lua(monitorName)}" })`);
            Hyprland.dispatch(`hl.dsp.workspace.toggle_special("${lua(n)}")`);
        } else {
            Hyprland.dispatch(`focusmonitor ${monitorName}`);
            Hyprland.dispatch(`togglespecialworkspace ${n}`);
        }
    }
}
