import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"

// A slice of a right-edge dock panel (spaced): the dock's surface with
// its frame round one section, joined to the right edge. Children are the
// section (set their width to `inner`). Gallery only.
//   inner: the section's width (default the calendar's M width)
Rectangle {
    id: root

    property int inner: CalendarLook.width.m
    default property alias content: body.data

    width: inner + 2 * Look.dockFrame
    height: body.childrenRect.height + 2 * Look.dockFrame
    radius: Look.dockRadius
    color: Look.surfaceColor(Look.barLevel)

    // Square on the screen edge (the right).
    Rectangle {
        anchors.right: parent.right
        width: parent.radius
        height: parent.height
        color: parent.color
    }

    Item {
        id: body
        x: Look.dockFrame
        y: Look.dockFrame
        width: root.inner
        height: childrenRect.height
    }
}
