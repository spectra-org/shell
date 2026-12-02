import Quickshell
import QtQuick
import "../../platform"
import Quickshell.Wayland
import "../../core"
import "../../modules/home"
import "blocks"
import "home"

// The home overview as a big panel (`[overview] place = "panel"`):
// HomeLook.overviewSize, at most overviewShare of the screen, centred (over
// a scrim only with `[overview] scrim = true`) on the screen spectra:home
// (or the popout's grid button) opened it on. Like MusicFloat: fades and
// grows in, Esc (back, then close) or a click outside closes; takes the keyboard and,
// a moment later, a Hyprland focus grab. Overlay, reserves nothing.
//   active: open on this screen
PanelWindow {
    id: panel

    property bool active: false

    readonly property int boxW: Math.round(Math.min(HomeLook.overviewSize.w, width * HomeLook.overviewShare))
    readonly property int boxH: Math.round(Math.min(HomeLook.overviewSize.h, height * HomeLook.overviewShare))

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
    WlrLayershell.namespace: "spectra-home"
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: active || shown > 0

    FocusGrab {
        want: panel.active
        windows: [panel]
        onCleared: Home.closeOverview()
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        // `[overview] scrim` (default off): the desktop stays as it is; a
        // click outside still closes.
        opacity: (Home.info?.overview?.scrim === true ? HomeLook.scrim : 0) * panel.shown

        MouseArea {
            anchors.fill: parent
            onClicked: Home.closeOverview()
        }
    }

    Surface {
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

        HomeOverview {
            anchors.fill: parent
            place: "panel"
            focus: true
            onCloseRequested: Home.closeOverview()
        }
    }
}
