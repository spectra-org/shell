import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/sharing"

// ShareIndicator's last row: a shared window's frame follows Hyprland's
// corners and border, 1:1. The window: surface with its border in outline.
Row {
    spacing: Look.space.xl

    Repeater {
        model: [
            {
                rounding: 0,
                border: 1,
                power: 2
            },
            {
                rounding: 10,
                border: 1,
                power: 2
            },
            {
                rounding: 10,
                border: 3,
                power: 2
            },
            {
                rounding: 20,
                border: 3,
                power: 2
            },
            {
                rounding: 20,
                border: 3,
                power: 4
            }
        ]

        Column {
            id: wc
            required property var modelData
            // On the border, as frame.js.
            readonly property real e: Math.max(modelData.border, Look.sharingFrame) + Look.sharingFrameGap
            spacing: Look.space.sm

            Text {
                text: "rounding " + wc.modelData.rounding + ", border " + wc.modelData.border + ", power " + wc.modelData.power
                color: Theme.onSurfaceVariant
                font.pixelSize: 12
            }
            Rectangle {
                width: 260
                height: 180
                color: Theme.tertiaryContainer

                // Hyprland's border is drawn outside the window.
                Rectangle {
                    x: 40 - wc.modelData.border
                    y: 30 - wc.modelData.border
                    width: 180 + 2 * wc.modelData.border
                    height: 120 + 2 * wc.modelData.border
                    radius: wc.modelData.rounding > 0 ? wc.modelData.rounding + wc.modelData.border : 0
                    color: Theme.outline
                }
                Rectangle {
                    x: 40
                    y: 30
                    width: 180
                    height: 120
                    radius: wc.modelData.rounding
                    color: Theme.surface
                }
                SharingFrames {
                    anchors.fill: parent
                    frames: [
                        {
                            x: 40 - wc.e,
                            y: 30 - wc.e,
                            w: 180 + 2 * wc.e,
                            h: 120 + 2 * wc.e,
                            dashed: false,
                            radius: wc.modelData.rounding > 0 ? wc.modelData.rounding + wc.e : 0,
                            power: wc.modelData.power,
                            line: Math.max(wc.modelData.border, Look.sharingFrame)
                        }
                    ]
                }
            }
        }
    }
}
