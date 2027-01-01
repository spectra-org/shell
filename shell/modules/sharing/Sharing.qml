pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "scope.js" as S
import "frame.js" as F

// Screen-share data derived from the daemon state. No visuals.
Singleton {
    id: root

    readonly property bool active: (Daemon.state?.modes ?? []).indexOf("sharing") >= 0
    // What is shared (state.sharing; null while the mode is on without share
    // data, `spectra mode sharing on`).
    readonly property var share: Daemon.state?.sharing ?? null
    // Shared monitor names (sorted) and whether a window is shared: [] and
    // false without share data.
    readonly property var monitors: share?.monitors ?? []
    readonly property bool window: share?.window ?? false
    // The comms monitor: the daemon's indicator monitor, else the role.
    readonly property var comms: share?.indicator ?? Daemon.state?.roles?.comms ?? null
    // How the indicator looks and where ([sharing.indicator]).
    readonly property var indicator: Daemon.state?.sharing_indicator ?? ({
            look: "chip",
            monitors: "all",
            frame: true,
            frame_monitors: "shared",
            workspace_mark: "encase"
        })
    // What this share hides (state.share_privacy): `items` in card order,
    // each {name, label, icon, hides, hidden, config, source, by, at, live};
    // `held` before the share is confirmed (nothing can change yet),
    // `changed` once anything differs from config, `shown` while anything
    // is shown during the share.
    readonly property var privacy: Daemon.state?.share_privacy ?? ({
            active: false,
            held: false,
            changed: false,
            shown: false,
            items: []
        })

    // Changes what this share hides: `op` "show" | "hide" | "reset",
    // `items` names or ["all"] (every live item), `source` "card" | "key".
    function privacyOverride(op: string, items: var, source: string): void {
        if (root.privacy.held)
            return;
        Daemon.send({
            type: "privacy_override",
            op: op,
            items: items,
            source: source
        });
    }
    // Flips the item `name` (live items only).
    function privacyToggle(name: string, source: string): void {
        const it = (root.privacy.items ?? []).find(i => i.name === name);
        if (it && it.live)
            root.privacyOverride(it.hidden ? "show" : "hide", [name], source);
    }

    // The sharePrivacy key: the bar on `monitor` (the focused one) pins its
    // share card with the keyboard. Nothing outside a share.
    signal privacyKey(string monitor)
    GlobalShortcut {
        appid: "spectra"
        name: "sharePrivacy"
        description: "Open the share card with the keyboard (what this share hides)"
        onPressed: {
            if (root.active)
                root.privacyKey(Hyprland.focusedMonitor?.name ?? "");
        }
    }

    readonly property var _share: ({
            monitors: root.monitors,
            comms: root.comms,
            screens: Quickshell.screens.map(s => s.name)
        })

    // How a shared workspace is marked, and which ones on a
    // monitor's bar ({ids, specials}; by name and monitor, never by label).
    readonly property string workspaceMark: {
        const m = root.indicator.workspace_mark;
        return (m === "tint" || m === "dot" || m === "none") ? m : "encase";
    }
    function marksOn(monitor: string): var {
        return root.marksIn(monitor, Hyprland.workspaces.values.map(w => ({
                    id: w.id,
                    name: w.name,
                    monitor: w.monitor?.name ?? ""
                })));
    }
    // The same for given workspaces ([{id, name, monitor}]).
    function marksIn(monitor: string, workspaces: var): var {
        if (!root.active || root.workspaceMark === "none")
            return {
                ids: [],
                specials: []
            };
        return S.marks(root.share?.workspaces ?? [], workspaces, monitor);
    }

    // {ids, specials, mark}: marksIn plus the mark, for the bar's
    // workspaces view (given workspaces@1's workspaces). `fakeMarks`
    // ({monitor: {ids, specials, mark}}) stands in per monitor (gallery).
    property var fakeMarks: null
    function marksFor(monitor: string, workspaces: var): var {
        const fake = root.fakeMarks?.[monitor];
        if (fake)
            return fake;
        return Object.assign({
            mark: root.workspaceMark
        }, root.marksIn(monitor, workspaces));
    }

    // The look shown on monitor `name` while sharing: "chip", "tab", "bar" or "".
    function lookOn(name: string): string {
        return root.active ? S.lookOn(root.indicator, root._share, name) : "";
    }

    // The frames on `screen` (a Quickshell screen),
    // [{x, y, w, h, dashed, radius, power}] in its logical px (frame.js);
    // `gap`: between a window's border and the frame, `line`: its width.
    function framesOn(screen: var, gap: real, line: real): var {
        if (!root.active || !(root.indicator.frame ?? false) || !screen)
            return [];
        const h = Hyprland.monitors.values.find(m => m.name === screen.name);
        const ipc = h?.lastIpcObject ?? {};
        const mon = {
            name: screen.name,
            id: h?.id ?? -1,
            x: screen.x,
            y: screen.y,
            w: screen.width,
            h: screen.height,
            reserved: ipc.reserved ?? [0, 0, 0, 0],
            active: h?.activeWorkspace?.name ?? "",
            special: ipc.specialWorkspace?.name ?? ""
        };
        const wins = root.windowTargets ? Hyprland.toplevels.values.map(t => {
            const o = t.lastIpcObject ?? {};
            return {
                address: o.address ?? t.address,
                monitor: o.monitor,
                workspace: o.workspace?.name,
                hidden: !!o.hidden || o.mapped === false,
                fullscreen: o.fullscreen ?? 0,
                at: o.at,
                size: o.size
            };
        }) : [];
        return root.framesIn(mon, wins, gap, line);
    }
    // The same for a given monitor and windows (frame.js's `mon` and `wins`).
    function framesIn(mon: var, wins: var, gap: real, line: real): var {
        if (!root.active || !(root.indicator.frame ?? false))
            return [];
        return F.frames(root.indicator, root.share, mon, wins, gap, line);
    }

    // Hyprland's monitor and window details are only filled by a refresh:
    // while a frame is wanted, poll (fast while a window is followed: it has
    // no resize event; moves, workspace switches and specials need it too).
    readonly property bool windowTargets: (share?.windows ?? []).length > 0
    readonly property bool _polling: root.active && (root.indicator.frame ?? false)
    Timer {
        running: root._polling
        repeat: true
        triggeredOnStart: true
        interval: root.windowTargets ? 100 : 1000
        onTriggered: {
            Hyprland.refreshMonitors();
            if (root.windowTargets)
                Hyprland.refreshToplevels();
        }
    }
}
