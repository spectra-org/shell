pragma Singleton

import Quickshell
import QtQuick
import "../../../core"
import "../../../designs/minimal"
import ".."
import "../../bar"
import "../../sharing"

// The api plugins' looks see (184), version 1: `import Spectra`. Read-only
// data and a few helpers; the per-instance part is the `plugin` object
// each slot's root gets (PluginContext.qml). Additions inside api 1 are
// fine; renames and removals need api 2 (docs/plugins/look.md). The comment
// above each member is its reference (tools/plugin-api, the docs site).
Singleton {
    id: root

    // The api this Spectra speaks.
    readonly property string api: "1.2"
    // Every workspace: `[{id, name, monitor, active, focused, special}]`.
    readonly property var workspaces: PluginData.workspaces
    // Every window: `[{id, class, icon, workspace, focused, floating,
    // fullscreen}]`; `icon` a Material Symbols name. Never a title.
    readonly property var windows: PluginData.windows
    // The time as the bar's clock shows it: a Date, updated every minute
    // (every second while a bar format shows seconds).
    readonly property var now: Clock.date
    // The active modes (`"gaming"`, `"sharing"`, …).
    readonly property var modes: Daemon.state?.modes ?? []
    // `{on, hides}`: a screen share is on, and what it hides. Hide your
    // private things while `on`.
    readonly property var sharing: ({
            on: Plugins.sharing,
            hides: (Sharing.privacy?.items ?? []).filter(i => i.hidden).map(i => i.name)
        })
    // The colour roles (`primary`, `onSurface`, `surfaceContainer`, …): use
    // these, never colour literals, so the plugin follows the theme.
    readonly property var theme: Theme
    // The size, spacing and type scale (`space.xs`, `radiusNormal`,
    // `barIconSize`, `type.body.size`, `fontFamily`, …), so the plugin follows
    // the style.
    readonly property var look: Look

    // The id of the workspace shown on a monitor (its connector); `0`: none.
    function activeWorkspace(monitor: string): int {
        const w = workspaces.find(w => w.monitor === monitor && w.active && !w.special);
        return w?.id ?? 0;
    }
    // The windows on a workspace id, in opening order.
    function windowsOn(workspace: int): var {
        return windows.filter(w => w.workspace === workspace);
    }
}
