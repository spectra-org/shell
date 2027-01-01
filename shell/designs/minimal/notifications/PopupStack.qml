import Quickshell
import QtQuick
import ".."
import Quickshell.Wayland
import "../../../platform"
import "../../../modules/notifications"
import "../../../modules/osd"

// Notification popups: the cards (PopupStackContent) at the
// top right. Overlay: reserves no space. The window is the cards plus
// Look.shadowRoom for their shadows; the input region is the cards only
// (mask). It takes the keyboard only while a reply field is open in it
// (a click outside closes the field). The cards keep Look.spacing (at
// least the shadow room) to the screen edges.
// Exclusive zone 0 keeps the cards beside the bar and the docks, but the
// compositor still counts their zones while a fullscreen window hides
// them: then -1 ignores every zone and the cards sit at the screen edge.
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
    readonly property bool fullscreen: Screens.fullscreenOn(screen?.name ?? "")
    exclusiveZone: fullscreen ? -1 : 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-notifications"
    WlrLayershell.keyboardFocus: content.replying ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {
        item: content
    }

    FocusGrab {
        want: content.replying && stack.visible
        windows: [stack]
        onCleared: Notifications.endReply()
    }

    PopupStackContent {
        id: content
        x: stack.room
        y: stack.room
        width: parent.width - 2 * stack.room
        height: implicitHeight
        active: stack.visible
        replyPlace: "popup:" + (stack.screen?.name ?? "")
    }
}
