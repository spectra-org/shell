import QtQuick
import "../../core"
import "../../modules/weather"
import "blocks"

// Weather in the bar: a small pill, condition symbol over the
// rounded temperature, no city. Hidden with no data or
// while a mode hides it.
Item {
    id: root

    readonly property bool empty: !Weather.barShown

    implicitHeight: pill.implicitHeight

    Pill {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        thickness: Look.barPillWidth
        spacing: 0
        Accessible.name: "Weather " + temp.text

        Icon {
            visible: name !== ""
            name: WeatherFormat.symbol(Weather.current?.condition ?? "", Weather.current?.is_day ?? true)
            size: Look.barIconSize
            filled: true
            color: WeatherFormat.stale ? Theme.outline : Theme.tertiary
        }
        Label {
            id: temp
            role: "caption"
            tabular: true
            color: WeatherFormat.stale ? Theme.outline : Theme.onSurface
            text: WeatherFormat.degrees(Weather.current?.temp)
        }
    }
}
