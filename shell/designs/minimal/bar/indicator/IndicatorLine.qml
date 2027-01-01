import QtQuick
import "../../../../core"
import "../../blocks"
import "../.."

// The bar look: the glyph over a short line that fills with the level.
//   indicator: the BarIndicator it draws
Column {
    id: root

    required property var indicator

    spacing: Look.space.xs

    IndicatorGlyph {
        anchors.horizontalCenter: parent.horizontalCenter
        indicator: root.indicator
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Look.barAudioLineWidth
        height: Look.barAudioLineHeight
        radius: height / 2
        color: Theme.surfaceContainerHighest

        Rectangle {
            width: parent.width * root.indicator.level
            height: parent.height
            radius: parent.radius
            color: root.indicator.levelColor
        }
    }
}
