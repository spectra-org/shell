import Quickshell
import QtQuick
import ".."
import Quickshell.Wayland

// Notification popups: the cards (PopupStackContent) at the
// top right. Overlay: reserves no space. The window is the cards plus
// Look.shadowRoom for their shadows; the input region is the cards only
// (mask). The cards keep Look.spacing (at least the shadow room) to the
// screen edges.
PanelWindow {
    id: stack

    anchors {
        top: true
        right: true
    }
    readonly property int room: Look.shadowRoom

    margins {
        top: Math.max(0, Look.spacing - stack.room)
        right: Math.max(0, Look.spacing - stack.room)
    }
    implicitWidth: Look.notifWidth - 2 * Look.spacing + 2 * room
    implicitHeight: Math.max(1, content.implicitHeight + 2 * room)
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {
        item: content
    }

    PopupStackContent {
        id: content
        x: stack.room
        y: stack.room
        width: parent.width - 2 * stack.room
        height: implicitHeight
        active: stack.visible
    }
}
