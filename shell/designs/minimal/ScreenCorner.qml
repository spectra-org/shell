import Quickshell
import Quickshell.Wayland
import QtQuick

// A screen corner piece as its own layer window (bar corners "all"):
// Look.barFillet square in one corner, no input, no reserved space, and it
// ignores other windows' reserved space (stays in the real corner).
//   atTop, atRight: which screen corner
PanelWindow {
    id: win

    property bool atTop: true
    property bool atRight: true

    anchors {
        top: win.atTop
        bottom: !win.atTop
        right: win.atRight
        left: !win.atRight
    }
    implicitWidth: Look.barFillet
    implicitHeight: Look.barFillet
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "spectra-screen-corner"
    color: "transparent"
    mask: Region {}

    ScreenCornerShape {
        atTop: win.atTop
        atRight: win.atRight
    }
}
