pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The next days: "tiles" (side by side, name, glyph, high, low, a range
// bar under each on a shared scale), "rows" (name, glyph, low, range bar,
// high) or "columns" (name, glyph, high, low under each other). Set
// `width`. Hidden with no days.
//   days: the daily forecast slice to show
//   look: "tiles" | "rows" | "columns"
Item {
    id: root

    property var days: []
    property string look: "tiles"

    readonly property var lows: days.map(d => d.low).filter(v => typeof v === "number")
    readonly property var highs: days.map(d => d.high).filter(v => typeof v === "number")
    readonly property real min: lows.length ? Math.min(...lows) : 0
    readonly property real max: highs.length ? Math.max(...highs) : 1

    visible: days.length > 0
    implicitHeight: look === "rows" ? rows.implicitHeight : look === "columns" ? columns.implicitHeight : tiles.implicitHeight

    Row {
        id: tiles
        visible: root.look === "tiles"
        width: parent.width
        spacing: Look.space.lg

        Repeater {
            model: root.look === "tiles" ? root.days : []

            Column {
                id: tile
                required property var modelData
                width: (tiles.width - (root.days.length - 1) * tiles.spacing) / Math.max(1, root.days.length)
                spacing: Look.space.sm

                Item {
                    width: parent.width
                    height: Look.icon.md
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Look.space.sm
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "label"
                            text: WeatherFormat.weekday(tile.modelData.date)
                        }
                        WeatherGlyph {
                            anchors.verticalCenter: parent.verticalCenter
                            size: Look.icon.md
                            condition: tile.modelData.condition ?? ""
                            color: Theme.onSurfaceVariant
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Look.space.xs
                        Label {
                            role: "label"
                            tabular: true
                            text: WeatherFormat.degrees(tile.modelData.high)
                        }
                        Label {
                            role: "caption"
                            tabular: true
                            color: Theme.outline
                            text: WeatherFormat.degrees(tile.modelData.low)
                        }
                    }
                }
                WeatherRange {
                    width: parent.width
                    low: tile.modelData.low
                    high: tile.modelData.high
                    min: root.min
                    max: root.max
                }
            }
        }
    }

    Column {
        id: rows
        visible: root.look === "rows"
        width: parent.width

        Repeater {
            model: root.look === "rows" ? root.days : []

            Item {
                id: row
                required property var modelData
                width: rows.width
                height: WeatherLook.dayRow + Look.space.xs

                Label {
                    id: rowName
                    width: WeatherLook.dayWidth - Look.space.lg
                    anchors.verticalCenter: parent.verticalCenter
                    role: "label"
                    text: WeatherFormat.weekday(row.modelData.date)
                }
                WeatherGlyph {
                    id: rowGlyph
                    anchors.left: rowName.right
                    anchors.verticalCenter: parent.verticalCenter
                    size: Look.icon.md
                    condition: row.modelData.condition ?? ""
                    color: Theme.onSurfaceVariant
                }
                Label {
                    id: rowLow
                    anchors.left: rowGlyph.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Look.control.md
                    horizontalAlignment: Text.AlignRight
                    role: "caption"
                    tabular: true
                    color: Theme.outline
                    text: WeatherFormat.degrees(row.modelData.low)
                }
                WeatherRange {
                    anchors.left: rowLow.right
                    anchors.right: rowHigh.left
                    anchors.margins: Look.space.md
                    anchors.verticalCenter: parent.verticalCenter
                    low: row.modelData.low
                    high: row.modelData.high
                    min: root.min
                    max: root.max
                }
                Label {
                    id: rowHigh
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Look.control.sm
                    horizontalAlignment: Text.AlignRight
                    role: "label"
                    tabular: true
                    text: WeatherFormat.degrees(row.modelData.high)
                }
            }
        }
    }

    Row {
        id: columns
        visible: root.look === "columns"
        width: parent.width

        Repeater {
            model: root.look === "columns" ? root.days : []

            Column {
                id: col
                required property var modelData
                width: columns.width / Math.max(1, root.days.length)
                spacing: Look.space.xs

                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    role: "caption"
                    color: Theme.onSurfaceVariant
                    text: WeatherFormat.weekday(col.modelData.date)
                }
                WeatherGlyph {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: Look.icon.md
                    condition: col.modelData.condition ?? ""
                    color: Theme.onSurfaceVariant
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    role: "label"
                    tabular: true
                    text: WeatherFormat.degrees(col.modelData.high)
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    role: "caption"
                    tabular: true
                    color: Theme.outline
                    text: WeatherFormat.degrees(col.modelData.low)
                }
            }
        }
    }
}
