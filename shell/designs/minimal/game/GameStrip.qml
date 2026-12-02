import Quickshell
import Quickshell.Wayland
import QtQuick
import ".."

// The HUD strip (`[gaming.overlay] place = "strip"`): a pill at
// the top (or bottom, `strip_edge`) of the game's own monitor while game
// mode is on. On the overlay layer so it shows over fullscreen games;
// click-through (empty input region), never takes focus, reserves nothing.
//   wanted: game mode is on and the game is on this screen
//   edge:   "top" | "bottom"
PanelWindow {
    id: win

    property bool wanted: false
    property string edge: "top"

    anchors {
        top: edge === "top"
        bottom: edge === "bottom"
    }
    margins {
        top: Look.space.sm
        bottom: Look.space.sm
    }
    implicitWidth: pill.implicitWidth
    implicitHeight: pill.implicitHeight
    exclusiveZone: 0
    visible: wanted
    color: "transparent"
    WlrLayershell.namespace: "spectra-game-strip"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    GameStripContent {
        id: pill
        anchors.fill: parent
    }
}
