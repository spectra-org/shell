pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import "../../../core"
import ".."
import "../blocks"

// The "tiles" look, like the home and lock cards: a header (the place in
// small capitals, the report time), the current conditions as a big tile
// (the glyph in its corner over a soft light of the
// condition, the temperature, the condition and feels like) beside
// small fact tiles (high/low today, wind; wide also humidity and
// sunset), then the forecast in a tile of its own. Set `width`.
//   (WeatherLookBase's inputs)
WeatherLookBase {
    id: root

    readonly property real tileGap: Look.space.sm
    readonly property real factW: wide ? (width - bigW - 2 * tileGap) / 2 : width - bigW - tileGap
    readonly property real bigW: wide ? width * 0.36 : width * 0.52
    readonly property real factH: WeatherLook.factIcon + 2 * Look.space.sm

    spacing: tileGap

    WeatherPlace {
        width: parent.width
        look: root
        caps: true
    }

    Item {
        width: parent.width
        height: 2 * root.factH + root.tileGap

        // The current tile: WeatherNow over its light.
        ClippingRectangle {
            id: big
            width: root.bigW
            height: parent.height
            radius: Look.radiusNormal
            color: Look.surfaceColor("high")

            WeatherGlow {
                anchors.fill: parent
                condition: root.current?.condition ?? ""
                isDay: root.current?.is_day ?? true
                stale: root.stale
                glowX: now.x + now.glyphX
                glowY: now.y + now.glyphY
            }
            WeatherNow {
                id: now
                x: Look.space.lg
                y: Look.space.md
                width: parent.width - x - Look.space.md
                height: parent.height - 2 * Look.space.md
                current: root.current
                stale: root.stale
            }
        }

        Grid {
            anchors.left: big.right
            anchors.leftMargin: root.tileGap
            columns: root.wide ? 2 : 1
            spacing: root.tileGap

            Repeater {
                model: root.facts.slice(0, root.wide ? 4 : 2)

                Rectangle {
                    id: fact
                    required property var modelData
                    width: root.factW
                    height: root.factH
                    radius: Look.radiusNormal
                    color: Look.surfaceColor("high")

                    Row {
                        x: Look.space.sm
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Look.space.sm
                        Rectangle {
                            width: WeatherLook.factIcon
                            height: width
                            radius: width / 2
                            color: Look.surfaceColor("highest")
                            Icon {
                                anchors.centerIn: parent
                                name: fact.modelData.icon
                                size: Look.icon.sm
                                color: Theme.onSurfaceVariant
                            }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Label {
                                role: "label"
                                tabular: true
                                text: fact.modelData.value
                            }
                            Label {
                                role: "caption"
                                color: Theme.onSurfaceVariant
                                text: fact.modelData.label
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        width: parent.width
        height: forecast.implicitHeight + 2 * Look.space.md
        radius: Look.radiusNormal
        color: Look.surfaceColor("high")

        WeatherForecast {
            id: forecast
            x: Look.space.md
            y: Look.space.md
            width: parent.width - 2 * Look.space.md
            wide: root.wide
            mode: root.hours
            showDays: root.showDays
            hourly: root.hourly
            daily: root.daily
        }
    }
}
