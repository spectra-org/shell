import Quickshell
import QtQuick
import Quickshell.Wayland
import "../../core"
import "../../platform"
import "../../modules/music"
import "blocks"
import "music"

// The music library floating (`[music] place = "float"`): a box of
// MusicLook.floatSize, at most MusicLook.floatShare of the screen, centred over a
// scrim on the screen it opened on. It fades and grows in (LargeAnim) and stays
// mapped until it has faded out. Esc (when nothing inside is open) or a click
// outside closes; the window takes the keyboard and, a moment later, a Hyprland
// focus grab, so a click on another window closes it too. Overlay, keeps clear of
// the bar, reserves nothing.
//   active: the library is open on this screen
PanelWindow {
    id: panel

    property bool active: false

    readonly property int boxW: Math.round(Math.min(MusicLook.floatSize.w, width * MusicLook.floatShare))
    readonly property int boxH: Math.round(Math.min(MusicLook.floatSize.h, height * MusicLook.floatShare))

    property real shown: active ? 1 : 0
    Behavior on shown {
        LargeAnim {}
    }

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-music"
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: active || shown > 0

    FocusGrab {
        want: panel.active
        windows: [panel]
        onCleared: Music.closePanel()
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        opacity: MusicLook.scrim * panel.shown

        MouseArea {
            anchors.fill: parent
            onClicked: Music.closePanel()
        }
    }

    Surface {
        id: box
        anchors.centerIn: parent
        width: panel.boxW
        height: panel.boxH
        radius: Look.radiusLarge
        level: "normal"
        floating: true
        opacity: panel.shown
        scale: 0.96 + 0.04 * panel.shown

        MouseArea {
            anchors.fill: parent
        }

        MusicApp {
            place: "float"
            anchors.fill: parent
            backdrop: box.color
            shown: panel.active
            focus: true
            dpr: panel.screen?.devicePixelRatio ?? 1
            onCloseRequested: Music.closePanel()
        }
    }
}
