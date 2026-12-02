import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The hero and tiles looks' first line: the place and the report time
// (WeatherCorner).
//   look: the WeatherLookBase; caps: the place in small capitals, its pin
//         kept without a name (tiles)
Item {
    id: place

    required property var look
    property bool caps: false

    height: Look.icon.md

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.xs
        visible: place.caps || place.look.name !== ""
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "location_on"
            filled: true
            size: Look.icon.sm
            color: Theme.onSurfaceVariant
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            color: place.caps ? Theme.onSurfaceVariant : Theme.onSurface
            font.capitalization: place.caps ? Font.AllUppercase : Font.MixedCase
            font.letterSpacing: place.caps ? 1 : 0
            text: place.look.name
        }
    }
    WeatherCorner {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        current: place.look.current
        stale: place.look.stale
    }
}
