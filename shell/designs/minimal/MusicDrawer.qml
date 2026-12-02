import Quickshell
import QtQuick
import "../../platform"
import Quickshell.Wayland
import "../../modules/music"
import "music"

// The music library as a drawer (`[music] place = "drawer"`):
// MusicLook.drawer out of the `position` edge (a corner: its side; top or
// bottom: as wide as the floating box, MusicLook.drawerShort high), centred
// along it, joined with fillets like the history and launcher drawers
// (EdgeDrawer). The window stays mapped (empty input region and nothing
// drawn while closed), so Hyprland's layer fade never plays over the slide.
// Takes the keyboard while open and, a moment later, a focus grab: a click
// elsewhere closes. Overlay, reserves nothing.
//   active: the library is open on this screen
PanelWindow {
    id: panel

    property bool active: false

    readonly property string edge: Music.edge
    readonly property bool side: edge === "left" || edge === "right"
    readonly property bool up: active || drawer.progress > 0

    anchors {
        top: panel.edge !== "bottom"
        bottom: panel.edge !== "top"
        left: panel.edge !== "right"
        right: panel.edge !== "left"
    }
    implicitWidth: side ? drawer.implicitWidth : 0
    implicitHeight: side ? 0 : drawer.implicitHeight
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-music"
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: true
    mask: Region {
        item: panel.up ? drawer.box : null
    }

    FocusGrab {
        want: panel.active
        windows: [panel]
        onCleared: Music.closePanel()
    }

    EdgeDrawer {
        id: drawer
        edge: panel.edge
        shown: panel.active
        // Along the edge: the drawer's length, at most the window less room
        // for the fillets and a gap.
        boxWidth: panel.side ? Math.min(MusicLook.drawer.w, Math.max(0, (panel.screen?.width ?? MusicLook.drawer.w) - 2 * Look.space.xl)) : Math.min(MusicLook.floatSize.w, Math.max(0, panel.width - 2 * fillet - 2 * Look.space.xl))
        boxHeight: panel.side ? Math.min(MusicLook.drawer.h, Math.max(0, panel.height - 2 * fillet - 2 * Look.space.xl)) : Math.min(MusicLook.drawerShort, Math.max(0, (panel.screen?.height ?? MusicLook.drawerShort) - 2 * Look.space.xl))
        x: panel.side ? 0 : (panel.width - width) / 2
        y: panel.side ? (panel.height - height) / 2 : 0
        width: implicitWidth
        height: implicitHeight

        MusicApp {
            place: "drawer"
            width: drawer.boxWidth
            height: drawer.boxHeight
            backdrop: Look.surfaceColor(Look.barLevel)
            shown: panel.active
            focus: true
            dpr: panel.screen?.devicePixelRatio ?? 1
            onCloseRequested: Music.closePanel()
        }
    }
}
