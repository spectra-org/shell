import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/radios"
import "../blocks"

// AP1: airplane mode as the first row of the radio popouts, a hairline
// under it. Left out without rfkill.
//   available, on: shown instead of the live ones (gallery)
ColumnLayout {
    id: root

    property bool available: Radios.available
    property bool on: Radios.airplane

    visible: available
    spacing: Look.space.xs

    RadioHeader {
        Layout.fillWidth: true
        icon: "flight"
        title: "Airplane mode"
        quiet: true
        checked: root.on
        onToggled: Radios.setAirplane(!root.on)
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: Look.space.xs
        Layout.rightMargin: Look.space.xs
        Layout.bottomMargin: Look.space.xs
        implicitHeight: Look.stroke.hairline
        color: Theme.outlineVariant
    }
}
