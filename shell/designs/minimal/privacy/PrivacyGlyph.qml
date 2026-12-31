import QtQuick
import "../../../core"
import "../../../modules/power"
import ".."
import "../blocks"

// One glyph in the privacy pill (049 PC2): a bar icon in a pill slot with a
// dot at its top right. The dot means an app has it open; the glyph's
// colour says allowed (onSurface) or blocked (error); idle is the dim
// outline colour. Hover, clicks and the card are the entry's.
//   glyph:    the symbol ("mic", "mic_off", "videocam", "screen_share")
//   color:    the glyph's colour
//   dot:      the dot's colour; transparent for none
//   ring:     the colour around the dot (the pill's)
//   pulse:    the dot fades in and out (the share's)
//   hovered:  (read) the pointer is over it
//   clicked(button)
Item {
    id: root

    property string glyph: "mic"
    property color color: Theme.outline
    property color dot: "transparent"
    property color ring: Look.surfaceColor("high")
    property bool pulse: false
    readonly property alias hovered: hover.hovered

    signal clicked(int button)

    implicitWidth: Look.barWsSlot
    implicitHeight: Look.barWsSlot

    Accessible.role: Accessible.Button
    Accessible.onPressAction: root.clicked(Qt.LeftButton)

    HoverHandler {
        id: hover
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: e => root.clicked(e.button)
    }

    Icon {
        id: icon
        anchors.centerIn: parent
        name: root.glyph
        filled: Look.barIconFilled
        size: Look.barIconSize
        color: root.color

        Behavior on color {
            SmallColorAnim {}
        }
    }

    Rectangle {
        id: pulseDot
        visible: root.dot.a > 0
        // Over the glyph's top right corner.
        x: icon.x + icon.width - width + Look.stroke.ring
        y: icon.y - Look.stroke.ring
        width: Look.sharingDot
        height: Look.sharingDot
        radius: Look.radiusFull
        color: root.dot
        border.width: Look.stroke.ring
        border.color: root.ring

        SequentialAnimation on opacity {
            running: root.pulse && root.visible && !Battery.batteryMode
            loops: Animation.Infinite
            // Held still in battery mode: back to fully shown.
            onRunningChanged: if (!running)
                pulseDot.opacity = 1
            NumberAnimation {
                to: Look.stateLayer.disabled
                duration: Look.sharingPulse / 2
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                to: 1
                duration: Look.sharingPulse / 2
                easing.type: Easing.InOutSine
            }
        }
    }
}
