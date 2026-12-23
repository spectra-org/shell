import QtQuick
import "blocks"
import "home"

// The home window's content: the overview, under a slim strip that holds the
// window's own buttons and moves the window while the desktop draws no title
// bar (179 WC1); on a tiling desktop there is no strip.
Item {
    id: root

    property alias info: overview.info
    property alias room: overview.room
    signal closeRequested

    readonly property real barHeight: controls.shown ? Look.control.md + 2 * Look.space.sm : 0

    WindowDragArea {
        width: root.width
        height: root.barHeight
    }
    WindowControls {
        id: controls
        x: root.width - Look.space.md - width
        y: Look.space.sm + (Look.control.md - height) / 2
    }

    HomeOverview {
        id: overview
        anchors.fill: parent
        anchors.topMargin: root.barHeight
        place: "window"
        focus: true
        onCloseRequested: root.closeRequested()
    }
}
