import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../../modules/welcome"

// The stepper's full-screen layer: the scrim (Hyprland blurs behind it, a
// layer rule on spectra-welcome) and the keyboard. The Overlay layer, as
// Hyprland draws a fullscreen window over the Top one; while a step's
// window is out the host unmaps it instead (the waiting pill shows).
PanelWindow {
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-welcome"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    WelcomeView {
        anchors.fill: parent
        focus: true
    }
}
