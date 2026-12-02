pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The "columns" hours: today's strip without its box, stretched to the width:
// the hour ("Now" first), the glyph, the temperature, and the chance of
// rain only when there is some (its place kept). Set `width`.
//   hours: the hourly forecast slice to show
Row {
    id: root

    property var hours: []
    // For the night glyphs (sunrise, sunset).
    property var daily: []

    visible: hours.length > 0

    Repeater {
        model: root.hours

        Column {
            id: cell
            required property var modelData
            required property int index
            readonly property real p: modelData.precip ?? 0
            width: root.width / Math.max(1, root.hours.length)
            spacing: Look.space.xs

            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                role: cell.index === 0 ? "label" : "caption"
                tabular: true
                color: cell.index === 0 ? Theme.primary : Theme.outline
                text: cell.index === 0 ? "Now" : WeatherFormat.hour(cell.modelData.time)
            }
            WeatherGlyph {
                anchors.horizontalCenter: parent.horizontalCenter
                size: Look.icon.md
                condition: cell.modelData.condition ?? ""
                isDay: WeatherFormat.isDayAt(cell.modelData.time, root.daily)
                color: cell.index === 0 ? Theme.onSurface : Theme.onSurfaceVariant
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                role: "label"
                tabular: true
                text: WeatherFormat.degrees(cell.modelData.temp)
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                role: "caption"
                tabular: true
                color: Theme.sky
                opacity: cell.p > 0 ? 1 : 0
                text: Math.round(cell.p) + "%"
            }
        }
    }
}
