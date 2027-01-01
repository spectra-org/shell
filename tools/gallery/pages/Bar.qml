import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/bar"
import "fakeItems.js" as Items

// The bar body at a short screen height, with workspaces, weather, clock,
// volume and a mode (no tray items: the tray needs D-Bus). Four cases on a
// screen-coloured backdrop: a left bar with round corners, a right bar
// with round corners, and a left bar with square ones. The fillets belong to
// the bar's window, so each case leaves Look.barFillet beside the bar.
Page {
    id: page

    // The mode shown: game mode.
    readonly property var galleryState: FakeModes.gaming({})
    readonly property var cases: [
        {
            label: "left, all",
            position: "left",
            corners: "all"
        },
        {
            label: "right, all",
            position: "right",
            corners: "all"
        },
        {
            label: "left, round",
            position: "left",
            corners: "round"
        },
        {
            label: "left, square",
            position: "left",
            corners: "square"
        }
    ]

    Row {
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            Column {
                id: c
                required property var modelData
                readonly property bool atRight: modelData.position === "right"

                spacing: Look.space.sm

                Text {
                    text: c.modelData.label
                    color: Theme.onSurfaceVariant
                    font.pixelSize: 12
                }

                Rectangle {
                    Component.onCompleted: Cells.add(c.modelData.label, this)
                    width: Look.barWidth + 2 * Look.barMargin + Look.barFillet + 120
                    height: 720
                    color: Theme.tertiaryContainer

                    BarContent {
                        x: c.atRight ? parent.width - width - Look.barMargin : Look.barMargin
                        y: Look.barMargin
                        width: Look.barWidth
                        height: parent.height - 2 * Look.barMargin
                        cfg: Object.assign({}, BarConfig.builtinDefault, {
                            position: c.modelData.position,
                            corners: c.modelData.corners,
                            entries: ["workspaces", "spacer", "tray", "weather", "clock", "audio", "modes"]
                        })
                        monitorName: "DP-1"
                        indicators: Items.indicators(true, 0.54, false, [
                            {
                                id: 1,
                                kind: "speaker",
                                label: "Speakers",
                                active: true
                            },
                            {
                                id: 2,
                                kind: "headphones",
                                label: "Headset",
                                active: false
                            }
                        ], null)
                        // The weather node's item.
                        indicatorFake: "weather"
                        workspaceSlots: Fake.workspaceSlots
                        workspaceSpecial: ""
                    }

                    Repeater {
                        model: c.modelData.corners === "all" && !Look.barFloating ? [true, false] : []

                        ScreenCornerShape {
                            required property bool modelData
                            atTop: modelData
                            atRight: !c.atRight
                            x: atRight ? parent.width - width : 0
                            y: atTop ? 0 : parent.height - height
                        }
                    }
                }
            }
        }
    }
}
