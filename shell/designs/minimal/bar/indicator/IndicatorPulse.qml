import QtQuick
import "../../../../core"
import "../../blocks"
import "../.."

// The glyph in the tone colour, pulsing while busy: a pill's slot.
//   indicator: the BarIndicator it draws
Icon {
    id: root

    required property var indicator

    name: indicator.it.icon
    size: Look.barIconSize
    filled: !indicator.it.outline
    color: indicator.glyphColor

    SequentialAnimation on opacity {
        running: root.indicator.it.busy ?? false
        loops: Animation.Infinite
        onRunningChanged: if (!running)
            root.opacity = 1
        NumberAnimation {
            to: 0.35
            duration: 600
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            to: 1
            duration: 600
            easing.type: Easing.InOutSine
        }
    }
}
