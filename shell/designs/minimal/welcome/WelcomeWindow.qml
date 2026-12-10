import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../../modules/welcome"

// The stepper's full-screen window: over the windows with the scrim and
// the keyboard, or (`behind`, an app's window open) under them without.
// Blur behind the scrim is Hyprland's: a layer rule on spectra-welcome.
//   behind: the Bottom layer, no scrim, no keyboard
PanelWindow {
    id: win

    property bool behind: false

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: behind ? WlrLayer.Bottom : WlrLayer.Top
    WlrLayershell.namespace: "spectra-welcome"
    WlrLayershell.keyboardFocus: behind ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

    WelcomeView {
        anchors.fill: parent
        behind: win.behind
        focus: !win.behind
    }
}
