import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../nodes/tray"

// TrayIcons' strips under the boards: the tinted icon images alone.
Column {
    spacing: Look.space.xl

    // Sharpness: Signal-like and WhatsApp-like icons at bar size and
    // twice that, as sent (plain Image at device pixels) and through
    // TrayIconImage (untinted, accent, shade, none, primary); edges must match.
    Column {
        spacing: Look.space.sm

        Label {
            role: "caption"
            text: "sharpness: as sent, untinted, accent, shade, none, primary (1x, 2x)"
        }
        Repeater {
            model: [Look.barIconSize, 2 * Look.barIconSize]

            Row {
                id: strip
                required property int modelData
                spacing: Look.space.md

                Repeater {
                    model: [FakeTray.signalIcon, FakeTray.greenIcon]

                    Row {
                        id: one
                        required property string modelData
                        spacing: Look.space.sm

                        Image {
                            width: strip.modelData
                            height: strip.modelData
                            source: one.modelData
                            sourceSize.width: strip.modelData * Screen.devicePixelRatio
                            sourceSize.height: strip.modelData * Screen.devicePixelRatio
                        }
                        Repeater {
                            model: [
                                {
                                    tinted: false,
                                    tint: "accent"
                                },
                                {
                                    tinted: true,
                                    tint: "accent"
                                },
                                {
                                    tinted: true,
                                    tint: "shade"
                                },
                                {
                                    tinted: true,
                                    tint: "none"
                                },
                                {
                                    tinted: true,
                                    tint: "primary"
                                }
                            ]

                            TrayIconImage {
                                required property var modelData
                                size: strip.modelData
                                source: one.modelData
                                tinted: modelData.tinted
                                tint: modelData.tint
                            }
                        }
                    }
                }
            }
        }
    }

    // tint_strength: the same icons (accent) at 1.0, 0.75, 0.6 and 0.5,
    // on the bar's surface next to the bar's own glyphs (barIconColor).
    Column {
        spacing: Look.space.sm

        Label {
            role: "caption"
            text: "accent (A) at tint_strength 1.0 / 0.75 / 0.6 / 0.5, primary (P) at 1.0 / 0.6, then the bar's own glyphs"
        }
        Repeater {
            model: [["accent", 1.0], ["accent", 0.75], ["accent", 0.6], ["accent", 0.5], ["primary", 1.0], ["primary", 0.6]]

            Surface {
                id: lvl
                required property var modelData
                width: strengthRow.width + 2 * Look.space.md
                height: Look.barIconSize + 2 * Look.space.sm
                level: Look.barLevel
                radius: Look.radiusFull

                Row {
                    id: strengthRow
                    x: Look.space.md
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Look.space.md

                    Label {
                        role: "caption"
                        width: Look.icon.lg * 2
                        text: (lvl.modelData[0] === "primary" ? "P " : "A ") + lvl.modelData[1].toFixed(2)
                    }
                    Repeater {
                        model: [FakeTray.shieldIcon, FakeTray.greenIcon, FakeTray.teamsIcon, FakeTray.chatIcon, FakeTray.signalIcon, FakeTray.cloudIcon, FakeTray.redBlueIcon, FakeTray.checkIcon, FakeTray.multiIcon]

                        TrayIconImage {
                            required property string modelData
                            size: Look.barIconSize
                            source: modelData
                            tint: lvl.modelData[0]
                            strength: lvl.modelData[1]
                        }
                    }
                    Repeater {
                        model: ["schedule", "volume_up", "wifi", "bluetooth", "notifications"]

                        Icon {
                            required property string modelData
                            name: modelData
                            size: Look.barIconSize
                            color: Look.barIconColor
                        }
                    }
                }
            }
        }
    }
}
