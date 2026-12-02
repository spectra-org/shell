import Quickshell
import QtQuick
import "../../platform"
import Quickshell.Wayland
import "../../modules/home"
import "home"

// The home overview as a drawer (`[overview] place =
// "drawer"`): HomeLook.drawerWidth out of the right edge, nearly full
// height, joined with fillets like the history drawer (EdgeDrawer). Stays
// mapped (empty input region while closed), so Hyprland's layer fade never
// plays over the slide. Takes the keyboard while open and, a moment later,
// a focus grab: a click elsewhere closes. Overlay, reserves nothing.
//   active: open on this screen
PanelWindow {
    id: panel

    property bool active: false
    readonly property bool up: active || drawer.progress > 0

    anchors {
        top: true
        bottom: true
        right: true
    }
    implicitWidth: drawer.implicitWidth
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-home"
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: true
    mask: Region {
        item: panel.up ? drawer.box : null
    }

    FocusGrab {
        want: panel.active
        windows: [panel]
        onCleared: Home.closeOverview()
    }

    EdgeDrawer {
        id: drawer
        edge: "right"
        shown: panel.active
        boxWidth: HomeLook.drawerWidth
        boxHeight: Math.max(0, panel.height - 2 * fillet - 2 * Look.space.xl)
        y: (panel.height - height) / 2
        width: implicitWidth
        height: implicitHeight

        HomeOverview {
            width: drawer.boxWidth
            height: drawer.boxHeight
            place: "drawer"
            focus: true
            onCloseRequested: Home.closeOverview()
        }
    }
}
