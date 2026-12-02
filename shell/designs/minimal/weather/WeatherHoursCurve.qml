pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The "curve" hours: the glyphs over the temperature curve, the hours under
// it ("Now" first, in the accent), then rain: small sky bars with their %
// from 30 % when any hour has some, else one quiet line. Set `width`.
//   hours: the hourly forecast slice to show
Column {
    id: root

    property var hours: []
    // For the night glyphs (sunrise, sunset).
    property var daily: []

    readonly property bool rain: hours.some(h => (h.precip ?? 0) > 0)
    readonly property real cell: width / Math.max(1, hours.length)

    visible: hours.length > 0
    spacing: Look.space.xs

    Row {
        Repeater {
            model: root.hours
            Item {
                required property var modelData
                required property int index
                width: root.cell
                height: Look.icon.md
                WeatherGlyph {
                    anchors.centerIn: parent
                    size: Look.icon.md
                    condition: parent.modelData.condition ?? ""
                    isDay: WeatherFormat.isDayAt(parent.modelData.time, root.daily)
                    color: parent.index === 0 ? Theme.onSurface : Theme.onSurfaceVariant
                }
            }
        }
    }

    WeatherCurve {
        width: parent.width
        temps: root.hours.map(h => h.temp)
    }

    Row {
        Repeater {
            model: root.hours
            Label {
                required property var modelData
                required property int index
                width: root.cell
                horizontalAlignment: Text.AlignHCenter
                role: index === 0 ? "label" : "caption"
                tabular: true
                color: index === 0 ? Theme.primary : Theme.outline
                text: index === 0 ? "Now" : WeatherFormat.hour(modelData.time)
            }
        }
    }

    // Rain: bars (and their % from 30 %) or one quiet line.
    Row {
        visible: root.rain
        Repeater {
            model: root.hours
            Column {
                id: rainCell
                required property var modelData
                readonly property real p: modelData.precip ?? 0
                width: root.cell
                spacing: Look.stroke.ring
                Item {
                    width: parent.width
                    height: WeatherLook.rainBar
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: WeatherLook.rainBar
                        height: Math.max(Look.stroke.ring, rainCell.p / 100 * WeatherLook.rainBar)
                        radius: Look.stroke.ring
                        color: rainCell.p > 0 ? Theme.sky : Theme.surfaceContainerHigh
                    }
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    role: "caption"
                    tabular: true
                    color: Theme.sky
                    opacity: rainCell.p >= 30 ? 1 : 0
                    text: Math.round(rainCell.p) + "%"
                }
            }
        }
    }
    Row {
        visible: !root.rain
        spacing: Look.space.xs
        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "water_drop"
            filled: true
            size: Look.icon.sm
            color: Theme.outline
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "caption"
            color: Theme.outline
            text: "No rain in the next " + root.hours.length + " hours"
        }
    }
}
