pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "xdph.js" as X
import "picker.js" as P
import "columns.js" as C

// The share picker's data (123, SP1): what xdph offers (its environment),
// the settings spectra-share-picker passes (SPECTRA_SHARE_PICKER), where each
// window is (Hyprland, by address), and when thumbnails may be taken. Data
// only. Window titles come from xdph's list and stay in this process (009).
Singleton {
    id: root

    readonly property var settings: {
        const d = {
            restore: false,
            refresh: 0,
            section: "screens",
            timeout: 120
        };
        try {
            return Object.assign(d, JSON.parse(Quickshell.env("SPECTRA_SHARE_PICKER") || "{}"));
        } catch (e) {
            return d;
        }
    }

    readonly property var outputs: X.outputs(Quickshell.env("XDPH_OUTPUT_SHARING_LIST"))
    readonly property var rawWindows: X.windows(Quickshell.env("XDPH_WINDOW_SHARING_LIST"))
    readonly property var rawWorkspaces: X.workspaces(Quickshell.env("XDPH_WORKSPACE_SHARING_LIST_V3"))

    // The monitor showing workspace `name` ("" when hidden).
    function shownOn(name: string): string {
        let on = "";
        for (const m of Hyprland.monitors.values) {
            const special = m.lastIpcObject?.specialWorkspace?.name ?? "";
            if (name !== "" && (m.activeWorkspace?.name === name || special === name))
                on = m.name;
        }
        return on;
    }

    // Address (hex, no 0x) -> {wsId, wsName, monitor, focused, toplevel}.
    // The monitor: the workspace's, else the window's own, else the one its
    // IPC info names by id (no titles involved).
    readonly property var where: {
        const out = {};
        const focused = Hyprland.monitors.values.find(m => m.name === root.focused)?.activeWorkspace ?? Hyprland.focusedWorkspace;
        const mons = Hyprland.monitors.values.map(m => ({
                    id: m.id,
                    name: m.name
                }));
        for (const t of Hyprland.toplevels.values) {
            const a = (t.address ?? "").toLowerCase().replace(/^0x/, "");
            if (a === "")
                continue;
            out[a] = {
                wsId: t.workspace?.id ?? 0,
                wsName: t.workspace?.name ?? "",
                monitor: C.windowMonitor(t.workspace?.monitor?.name || (t.monitor?.name ?? ""), t.lastIpcObject?.monitor, mons),
                focused: t.workspace !== null && t.workspace === focused,
                toplevel: t.wayland ?? null
            };
        }
        return out;
    }

    readonly property var capturable: P.capturable(rawWindows)
    // Each window with its workspace, monitor (columns, 138) and whether
    // that workspace is shown on it.
    readonly property var windows: P.order(rawWindows, where).map(w => {
        const p = where[w.address];
        const ws = p?.wsName ?? "";
        return Object.assign({}, w, {
            ws: ws,
            monitor: p?.monitor ?? "",
            special: ws.startsWith("special:"),
            shownOn: root.shownOn(ws),
            source: capturable.indexOf(w.address) >= 0 ? (p?.toplevel ?? null) : null
        });
    })

    // Each workspace with the monitor showing it ("" when hidden), the
    // monitor it lives on (Hyprland's, else its windows', else xdph's
    // only output; "" = unknown) and its window count.
    readonly property var workspaces: rawWorkspaces.map(w => {
        const shownOn = root.shownOn(w.name);
        // Its windows, for a preview drawn from them (a hidden workspace has
        // no still): each window's own still where it may be taken.
        const wins = [];
        let monName = shownOn;
        for (const t of Hyprland.toplevels.values) {
            if (t.workspace?.name !== w.name)
                continue;
            monName = monName || (t.workspace?.monitor?.name ?? "");
            const o = t.lastIpcObject ?? {};
            if (!o.at || !o.size)
                continue;
            const a = (t.address ?? "").toLowerCase().replace(/^0x/, "");
            wins.push({
                x: o.at[0],
                y: o.at[1],
                w: o.size[0],
                h: o.size[1],
                cls: o.class ?? "",
                source: capturable.indexOf(a) >= 0 ? (t.wayland ?? null) : null
            });
        }
        const hyprMon = Hyprland.workspaces.values.find(h => h.name === w.name)?.monitor?.name ?? "";
        const monitor = hyprMon || monName || (w.outputs.length === 1 ? w.outputs[0] : "");
        const out = outputs.find(o => o.name === (monitor || (w.outputs[0] ?? ""))) ?? null;
        return Object.assign({}, w, {
            shownOn: shownOn,
            monitor: monitor,
            count: wins.length,
            mock: P.mock(out, wins)
        });
    })

    // Thumbnails: false until the daemon took the claim (or none runs).
    property bool captures: false
    // Bumped for every refresh (`[sharing.picker] refresh`).
    property int shot: 0

    function claim(): void {
        // A refresh the daemon did not take keeps the frames there are.
        ClaimLink.claim(outputs.map(o => o.name), capturable, ok => {
            if (!ok)
                return;
            root.captures = true;
            root.shot++;
        });
    }

    Timer {
        interval: Math.max(1, root.settings.refresh) * 1000
        running: root.settings.refresh > 0 && root.captures
        repeat: true
        onTriggered: root.claim()
    }

    // The focused monitor: what Hyprland said as the wrapper started (this
    // process's own focusedMonitor stays unset until an event), else the
    // main monitor the wrapper passes, else Quickshell's.
    readonly property string focused: settings.screen || (Hyprland.focusedMonitor?.name ?? "")

    // The windows on `screenName`'s shown workspace, global boxes
    // [{x, y, w, h, floating}] (for SR1's click on a window). Numbers only.
    function windowBoxes(screenName: string): var {
        const mon = Hyprland.monitors.values.find(m => m.name === screenName);
        const ws = mon?.activeWorkspace?.id;
        const out = [];
        for (const t of Hyprland.toplevels.values) {
            const o = t.lastIpcObject ?? {};
            if (o.at && o.size && t.workspace?.id === ws)
                out.push({
                    x: o.at[0],
                    y: o.at[1],
                    w: o.size[0],
                    h: o.size[1],
                    floating: o.floating === true
                });
        }
        return out;
    }

    Component.onCompleted: {
        Hyprland.refreshMonitors();
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
    }
}
