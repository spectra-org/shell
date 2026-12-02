import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import "../shell/core"
import "../shell/designs/minimal"

// A toplevel as Hyprland draws it for the scene pages (the user's
// decoration: rounding 25, a 3 px border outside the window, the active one
// in the accent), the app's content clipped to its corners. Gallery only.
//   active: focused (accent border); floating: a shadow
Item {
    id: win

    property bool active: false
    property bool floating: false
    readonly property int rounding: 25
    readonly property int border: 3
    default property alias content: body.data

    RectangularShadow {
        anchors.fill: frame
        visible: win.floating
        radius: frame.radius
        blur: 36
        offset.y: 8
        color: Qt.alpha(Theme.shadow, 0.45)
    }

    Rectangle {
        id: frame
        anchors.fill: parent
        anchors.margins: -win.border
        radius: win.rounding + win.border
        color: win.active ? Theme.primary : Theme.outlineVariant
    }

    ClippingRectangle {
        id: body
        anchors.fill: parent
        radius: win.rounding
        color: Look.surfaceColor("normal")
    }
}
