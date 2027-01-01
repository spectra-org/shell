import QtQuick
import "../../../../core"
import "../../blocks"
import "../.."

// The ring look: the glyph in a thin ring that fills with the level.
//   indicator: the BarIndicator it draws
Ring {
    id: root

    required property var indicator

    size: Look.barAudioRingSize
    thickness: Look.barAudioRingThickness
    value: indicator.level
    accent: indicator.levelColor

    IndicatorGlyph {
        anchors.centerIn: parent
        indicator: root.indicator
    }
}
