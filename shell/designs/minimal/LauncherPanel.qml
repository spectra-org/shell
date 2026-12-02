import Quickshell
import Quickshell.Hyprland
import QtQuick
import Quickshell.Wayland
import "../../modules/bar"
import "../../modules/launcher"

// App launcher window, toggled by spectra:launcher, one per screen
// (`active` on the launcher's screen): a full-screen overlay (it ignores
// the bar's reserved space and leaves room for the bar itself) holding
// LauncherFrame at Launcher.position. Only the box takes input (mask);
// a click anywhere else closes (focus grab), Esc closes. Shown once the
// launcher is ready (Launcher.shown: its place is known) and kept visible
// until the close motion ends. Reserves no space.
//   active: this is the launcher's screen
PanelWindow {
    id: panel

    property bool active: false
    readonly property bool open: active && Launcher.shown
    readonly property var barCfg: BarConfig.forScreen(screen?.name ?? "")

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-launcher"
    WlrLayershell.keyboardFocus: panel.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: panel.open || frame.progress > 0
    mask: Region {
        item: frame.box
    }

    HyprlandFocusGrab {
        active: panel.open && panel.visible
        windows: [panel]
        onCleared: Launcher.hide()
    }

    // The results stay as they were while the launcher closes (hide()
    // clears the query).
    property var results: []
    Binding {
        target: panel
        property: "results"
        value: Launcher.results
        when: panel.open
        restoreMode: Binding.RestoreNone
    }

    LauncherFrame {
        id: frame
        anchors.fill: parent
        shown: panel.open
        results: panel.results
        atRight: panel.barCfg.position === "right"
        reserve: panel.barCfg.enable ? Look.barWidth + 2 * Look.barMargin : 0
    }
}
