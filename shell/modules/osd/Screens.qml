pragma Singleton

import Quickshell
import Quickshell.Hyprland
import "../bar"

// What the OSD and the panels need to know about the screens.
Singleton {
    id: root

    // A screen's name: "Built-in" for a laptop panel, else the monitor's
    // model (its EDID), else its port.
    function label(name: string): string {
        if (/^(eDP|LVDS|DSI)/.test(name))
            return "Built-in";
        for (const m of Hyprland.monitors.values)
            if (m.name === name)
                return m.lastIpcObject?.model || name;
        return name;
    }

    // Whether a fullscreen window has this monitor: on its special
    // workspace while one is open (bar Specials), else on its active one.
    function fullscreenOn(name) {
        const m = Hyprland.monitors.values.find(x => x.name === name);
        if (!m)
            return false;
        const special = Specials.byMonitor[name] ?? "";
        if (special !== "") {
            const ws = Hyprland.workspaces.values.find(w => w.name === "special:" + special);
            return ws?.hasFullscreen ?? false;
        }
        return m.activeWorkspace?.hasFullscreen ?? false;
    }

    // Whether another monitor touches this monitor's `edge` ("left" |
    // "right" | "top" | "bottom"): the pointer crosses that edge to change
    // monitors, so a hover strip there would fire on every crossing.
    function edgeShared(name, edge) {
        const all = Hyprland.monitors.values;
        const m = all.find(x => x.name === name);
        if (!m)
            return false;
        // Logical size: Hyprland reports pixels; scale and a 90/270 turn change it.
        const size = x => {
            const turned = (x.lastIpcObject?.transform ?? 0) % 2 === 1;
            const s = x.scale > 0 ? x.scale : 1;
            return {
                w: (turned ? x.height : x.width) / s,
                h: (turned ? x.width : x.height) / s
            };
        };
        const a = size(m);
        return all.some(o => {
            if (o === m)
                return false;
            const b = size(o);
            const overlapY = o.y < m.y + a.h && m.y < o.y + b.h;
            const overlapX = o.x < m.x + a.w && m.x < o.x + b.w;
            if (edge === "right")
                return overlapY && Math.abs(o.x - (m.x + a.w)) <= 1;
            if (edge === "left")
                return overlapY && Math.abs(o.x + b.w - m.x) <= 1;
            if (edge === "bottom")
                return overlapX && Math.abs(o.y - (m.y + a.h)) <= 1;
            return overlapX && Math.abs(o.y + b.h - m.y) <= 1;
        });
    }
}
