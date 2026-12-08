import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../../modules/idle"
import ".."

// The idle dim (166 ID1) on one screen: an overlay over everything that
// reserves nothing and takes no input (empty mask), so the input that
// wakes goes where it was aimed. Mapped only while dimmed; it goes at once.
PanelWindow {
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    visible: Idle.dimmed
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-idle-dim"
    color: "transparent"
    mask: Region {}

    DimScrim {
        anchors.fill: parent
        shown: Idle.dimmed
        hint: Idle.dimHint
        secondsLeft: Idle.screensOffIn
    }
}
