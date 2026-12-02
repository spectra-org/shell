pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "blocks"
import "weather"

// Hourly forecast: a tonal strip of cells (time, symbol,
// temperature, chance of rain), wrapped onto more rows when the width is too
// small. Set `width`. Hidden with no hours. Corners concentric inside a
// radiusLarge card.
Rectangle {
    id: root

    required property var hours
    readonly property int minCellWidth: WeatherLook.hourWidth

    visible: hours.length > 0
    implicitHeight: grid.implicitHeight + 2 * Look.space.sm
    radius: Look.radiusInside(Look.radiusLarge)
    color: Look.surfaceColor("high")

    Grid {
        id: grid
        x: Look.space.xs
        y: Look.space.sm
        width: parent.width - 2 * Look.space.xs
        columns: Math.max(1, Math.min(root.hours.length, Math.floor(width / root.minCellWidth)))
        rowSpacing: Look.space.sm

        Repeater {
            model: root.hours

            Column {
                id: cell

                required property var modelData

                width: grid.width / grid.columns
                spacing: Look.space.xs

                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    role: "caption"
                    tabular: true
                    color: Theme.onSurfaceVariant
                    text: WeatherFormat.clock(cell.modelData.time)
                }
                WeatherGlyph {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: Look.icon.md
                    condition: cell.modelData.condition ?? ""
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    role: "bodySmall"
                    tabular: true
                    text: WeatherFormat.degrees(cell.modelData.temp)
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    visible: typeof cell.modelData.precip === "number"
                    role: "caption"
                    tabular: true
                    color: Theme.primary
                    text: Math.round(cell.modelData.precip) + "%"
                }
            }
        }
    }
}
