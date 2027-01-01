import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../nodes/power"

// The battery entry (166 BB1) and its popout (BP, PP1) with fake power
// states (no UPower): the bar's battery item at 80 % discharging, 15 % low, 5 %
// critical, 64 % charging and 100 % full on AC; the popout at 80 %
// (balanced), 5 % critical (power saver) and charging.
Page {
    id: page

    // glyph and level: what the power node computes for this state.
    function st(pc, charge, onBattery, time, rate, profile, degraded, glyph, level) {
        return {
            glyph: glyph,
            level: level,
            present: true,
            upower: true,
            percent: pc,
            charge: charge,
            onBattery: onBattery,
            timeLeftS: time,
            rateW: rate,
            profile: profile,
            profiles: ["performance", "balanced", "power-saver"],
            degraded: degraded,
            low: 15,
            critical: 5
        };
    }
    // The bar's battery item in this case.
    function item(b) {
        return FakeIndicators.batteryItem({
            icon: b.icon,
            label: b.percent + "%",
            tooltip: b.words,
            tone: b.tone ?? "normal",
            charge: b.charge ?? "none"
        });
    }
    readonly property var d80: st(80, "discharging", true, 11520, 9.4, "balanced", null, "battery_5_bar", "normal")
    readonly property var low: st(15, "discharging", true, 2280, 8.1, "balanced", null, "battery_1_bar", "low")
    readonly property var crit: st(5, "discharging", true, 540, 7.6, "power-saver", null, "battery_alert", "critical")
    readonly property var chg: st(64, "charging", false, 3900, 38.2, "performance", "high-operating-temperature", "battery_charging_60", "normal")
    readonly property var full: st(100, "full", false, 0, null, "balanced", null, "power", "normal")

    readonly property var entries: [
        {
            label: "80 %",
            info: d80,
            item: {
                icon: "battery_5_bar",
                percent: 80,
                words: "Battery 80%, 3 h 12 min left"
            }
        },
        {
            label: "15 % low",
            info: low,
            item: {
                icon: "battery_1_bar",
                percent: 15,
                words: "Battery 15%, 38 min left",
                tone: "warn",
                charge: "low"
            }
        },
        {
            label: "5 % critical",
            info: crit,
            item: {
                icon: "battery_alert",
                percent: 5,
                words: "Battery 5%, 9 min left",
                tone: "urgent",
                charge: "critical"
            }
        },
        {
            label: "64 % charging",
            info: chg,
            item: {
                icon: "battery_charging_60",
                percent: 64,
                words: "Battery 64%, charging",
                tone: "active",
                charge: "charging"
            }
        },
        {
            label: "100 % on AC",
            info: full,
            item: {
                icon: "power",
                percent: 100,
                words: "Battery 100%, plugged in"
            }
        }
    ]
    readonly property var popouts: [
        {
            label: "80 %, balanced",
            info: d80,
            item: page.entries[0].item
        },
        {
            label: "5 % critical, power saver",
            info: crit,
            item: page.entries[2].item
        },
        {
            label: "charging, degraded",
            info: chg,
            item: page.entries[3].item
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

                        BarIndicator {
                            anchors.centerIn: parent
                            width: parent.width
                            item: page.item(e.modelData.item)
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

                            BarIndicator {
                                id: entry
                                anchors.left: parent.left
                                anchors.right: parent.right
                                y: parent.height - 60
                                item: page.item(c.modelData.item)
                            }
                        }

                        Case {
                            states: ({
                                    "power@1": c.modelData.info
                                })
                            BarPopoutBody {
                                x: Look.barWidth + 2 * Look.barMargin
                                width: parent.width - Look.barWidth - 2 * Look.barMargin
                                height: parent.height
                                shown: true
                                anchorY: bar.y + entry.y + entry.height / 2
                                content: Component {
                                    PowerPopout {}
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
