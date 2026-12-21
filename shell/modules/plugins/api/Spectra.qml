pragma Singleton

import Quickshell
import QtQuick
import "../../../core"
import "../../../designs/minimal"
import ".."
import "../../sharing"

// The api QML plugins see (184), version 1: `import Spectra`. Read-only
// data and a few helpers; the per-instance part (settings, monitor,
// run, stream, log, the popout) is the `plugin` object each plugin root
// gets. Additions inside api 1 are fine; renames and removals need api 2
// (docs/plugins/qml.md).
//   api:        "1.0"
//   workspaces: [{id, name, monitor, active, focused, special}]
//   windows:    [{id, class, icon, workspace, focused, floating, fullscreen}]
//               (never titles)
//   modes:      the active modes ("gaming", "sharing", …)
//   sharing:    {on, hides: [what this share hides]}
//   theme:      Theme (colour roles: primary, onSurface, surfaceContainer, …)
//   look:       Look (the scale: space, radius, icon, type, motion, bar sizes)
//   activeWorkspace(monitor): that monitor's shown workspace id (0: none)
//   windowsOn(workspace): the windows on a workspace id, in opening order
Singleton {
    id: root

    readonly property string api: "1.0"
    readonly property var workspaces: PluginData.workspaces
    readonly property var windows: PluginData.windows
    readonly property var modes: Daemon.state?.modes ?? []
    readonly property var sharing: ({
            on: Plugins.sharing,
            hides: (Sharing.privacy?.items ?? []).filter(i => i.hidden).map(i => i.name)
        })
    readonly property var theme: Theme
    readonly property var look: Look

    function activeWorkspace(monitor: string): int {
        const w = workspaces.find(w => w.monitor === monitor && w.active && !w.special);
        return w?.id ?? 0;
    }
    function windowsOn(workspace: int): var {
        return windows.filter(w => w.workspace === workspace);
    }
}
