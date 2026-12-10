import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../../core"
import ".."

// The waiting pill's surface: the Top layer at the bottom edge, no
// keyboard and no reserved space, so it never takes the focus from the
// step's window; Hyprland draws a fullscreen window over it.
PanelWindow {
    anchors.bottom: true
    margins.bottom: Look.space.xl
    implicitWidth: bar.implicitWidth + 2 * Look.space.md
    implicitHeight: bar.implicitHeight + 2 * Look.space.md
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "spectra-welcome-wait"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    WelcomeWaitBar {
        id: bar
        anchors.centerIn: parent
    }
}
