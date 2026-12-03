pragma Singleton

import Quickshell
import QtQuick

// The daemon state of each mode for a page's galleryState (shell.qml), as
// the daemon publishes it (docs/protocol.md): the modes list plus what the
// mode's feature adds. One monitor, DP-1. Gallery only.
Singleton {
    // Game mode on DP-1. `gaming` over [gaming]'s defaults: dock "replace",
    // overlay "panel" (the side panel) or "strip" (the HUD at strip_edge).
    function gaming(gaming: var): var {
        return {
            modes: ["gaming"],
            stats: {
                shown: true,
                monitor: "DP-1"
            },
            game: {
                monitor: "DP-1",
                class: "steam_app_1145350"
            },
            gaming: Object.assign({
                dock: "replace",
                overlay: "panel",
                strip_edge: "top"
            }, gaming ?? {})
        };
    }

    // Sharing DP-1 whole. `indicator` over [sharing.indicator]'s defaults,
    // `share` over state.sharing (e.g. workspaces: ["1"]).
    function sharing(indicator: var, share: var): var {
        return {
            modes: ["sharing"],
            sharing: Object.assign({
                monitors: ["DP-1"],
                window: false,
                full: ["DP-1"],
                regions: [],
                workspaces: [],
                windows: []
            }, share ?? {}),
            sharing_indicator: Object.assign({
                look: "chip",
                monitors: "all",
                frame: true,
                frame_monitors: "shared",
                workspace_mark: "encase"
            }, indicator ?? {})
        };
    }

    function locked(): var {
        return {
            modes: ["locked"]
        };
    }
}
