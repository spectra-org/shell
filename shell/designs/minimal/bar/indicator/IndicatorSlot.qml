import QtQuick
import "../../../../core"
import "../../blocks"
import "../.."

// The glyph look: the pulsing glyph in a control-sized slot.
//   indicator: the BarIndicator it draws
Item {
    id: root

    required property var indicator

    implicitWidth: Look.control.sm
    implicitHeight: Look.control.sm

    IndicatorPulse {
        anchors.centerIn: parent
        indicator: root.indicator
    }
}
