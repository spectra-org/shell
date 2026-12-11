import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../../modules/welcome"

// The stepper's full-screen layer: the scrim (Hyprland blurs behind it, a
// layer rule on spectra-welcome) and the keyboard. The Overlay layer, as
// Hyprland draws a fullscreen window over the Top one. Mapped only while
// `wanted`; while Spectra's polkit sheet is up it is not mapped again (a
// layer mapped later is drawn above it and takes the keys).
PanelWindow {
    id: win

    property bool wanted: false

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    visible: false
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-welcome"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Binding {
        target: win
        property: "visible"
        value: win.wanted
        when: !win.wanted || !Welcome.prompt
        restoreMode: Binding.RestoreNone
    }

    WelcomeView {
        anchors.fill: parent
        focus: true
    }
}
