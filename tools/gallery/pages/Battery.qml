import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/battery"
import "../shell/designs/minimal/blocks"

// The battery entry (166 BB1) and its popout (BP, PP1) with fake power
// states (no UPower): the entry at 80 % discharging, 15 % low, 5 %
// critical, 64 % charging and 100 % full on AC; the popout at 80 %
// (balanced), 5 % critical (power saver) and charging.
Page {
    id: page

    function st(pc, charge, onBattery, time, rate, profile, degraded) {
        return {
            present: true,
            upower: true,
            percent: pc,
            charge: charge,
            on_battery: onBattery,
            time_left_s: time,
            rate_w: rate,
            profile: profile,
            profiles: ["performance", "balanced", "power-saver"],
            degraded: degraded,
            low: 15,
            critical: 5
        };
    }
    readonly property var d80: st(80, "discharging", true, 11520, 9.4, "balanced", null)
    readonly property var low: st(15, "discharging", true, 2280, 8.1, "balanced", null)
    readonly property var crit: st(5, "discharging", true, 540, 7.6, "power-saver", null)
    readonly property var chg: st(64, "charging", false, 3900, 38.2, "performance", "high-operating-temperature")
    readonly property var full: st(100, "full", false, 0, null, "balanced", null)

    readonly property var entries: [
        {
            label: "80 %",
            info: d80
        },
        {
            label: "15 % low",
            info: low
        },
        {
            label: "5 % critical",
            info: crit
        },
        {
            label: "64 % charging",
            info: chg
        },
        {
            label: "100 % on AC",
            info: full
        }
    ]
    readonly property var popouts: [
        {
            label: "80 %, balanced",
            info: d80
        },
        {
            label: "5 % critical, power saver",
            info: crit
        },
        {
            label: "charging, degraded",
            info: chg
        }
    ]

    readonly property int boxWidth: Look.barWidth + 2 * Look.barMargin + Look.barPopoutMaxWidth + Look.space.lg
    readonly property int boxHeight: 360

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl

            Repeater {
                model: page.entries

                Column {
                    id: e
                    required property var modelData
                    spacing: Look.space.sm

                    Label {
                        role: "caption"
                        text: e.modelData.label
                    }
                    Surface {
                        width: Look.barWidth
                        height: Look.barWidth * 2
                        level: Look.barLevel
                        radius: Look.barFloating ? Look.radiusFull : Look.radiusSmall

                        BatteryEntry {
                            anchors.centerIn: parent
                            width: parent.width
                            info: e.modelData.info
                        }
                    }
                }
            }
        }

        Row {
            spacing: Look.space.xl

            Repeater {
                model: page.popouts

                Column {
                    id: c
                    required property var modelData
                    spacing: Look.space.sm

                    Label {
                        role: "caption"
                        text: c.modelData.label
                    }

                    Rectangle {
                        width: page.boxWidth
                        height: page.boxHeight
                        radius: Look.radiusSmall
                        color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
                        clip: true

                        Surface {
                            id: bar
                            x: Look.barMargin
                            y: Look.barMargin
                            width: Look.barWidth
                            height: parent.height - 2 * Look.barMargin
                            level: Look.barLevel
                            radius: Look.barFloating ? Look.radiusFull : 0

                            BatteryEntry {
                                id: entry
                                anchors.left: parent.left
                                anchors.right: parent.right
                                y: parent.height - 60
                                info: c.modelData.info
                            }
                        }

                        BarPopoutBody {
                            x: Look.barWidth + 2 * Look.barMargin
                            width: parent.width - Look.barWidth - 2 * Look.barMargin
                            height: parent.height
                            shown: true
                            anchorY: bar.y + entry.y + entry.height / 2
                            content: Component {
                                BatteryCard {
                                    info: c.modelData.info
                                }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: "transparent"
                            border.width: Look.stroke.hairline
                            border.color: Theme.outline
                        }
                    }
                }
            }
        }
    }
}
