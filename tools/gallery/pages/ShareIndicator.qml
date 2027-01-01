import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/sharing"
import "../shell/modules/bar"
import "../shell/modules/sharing"
import "fakeItems.js" as Items

// The share indicator, as in docs/designs/mockups/ShareIndicator:
// bars while sharing (chip in the modes entry, chip at the end of a bar
// without modes, the bar in errorContainer, the red glyph of a bar
// with the tab look, a bar the scope leaves out), the chip's card (a monitor
// and a window; the mode without share data), the tab and the
// frame on a screen-coloured backdrop.
Page {
    id: page

    readonly property var galleryState: FakeModes.sharing({}, {})
    readonly property var withModes: ["workspaces", "spacer", "weather", "clock", "audio", "modes"]
    readonly property var cases: [
        {
            label: "SI1 chip",
            look: "chip",
            entries: page.withModes
        },
        {
            label: "SI1, no modes entry",
            look: "chip",
            entries: ["workspaces", "spacer", "weather", "clock", "audio"]
        },
        {
            label: "\"sharing\" entry, 2nd",
            look: "chip",
            entries: ["workspaces", "sharing", "spacer", "weather", "clock", "audio", "modes"]
        },
        {
            label: "WS-R1 encase (4)",
            look: "chip",
            entries: page.withModes,
            marks: {
                ids: [4],
                specials: []
            },
            mark: "encase"
        },
        {
            label: "WS-R1 encase, active (2)",
            look: "chip",
            entries: page.withModes,
            marks: {
                ids: [2],
                specials: []
            },
            mark: "encase"
        },
        {
            label: "WS-R2 tint (4)",
            look: "chip",
            entries: page.withModes,
            marks: {
                ids: [4],
                specials: []
            },
            mark: "tint"
        },
        {
            label: "WS-R3 dot (4)",
            look: "chip",
            entries: page.withModes,
            marks: {
                ids: [4],
                specials: []
            },
            mark: "dot"
        },
        {
            label: "SI4 bar",
            look: "bar",
            entries: page.withModes
        },
        {
            label: "tab look: red glyph",
            look: "tab",
            entries: page.withModes
        },
        {
            label: "out of scope / none",
            look: "",
            entries: page.withModes
        }
    ]

    // One monitor per case with the desk's workspaces, and its shared
    // workspaces and their mark (Sharing's fake per monitor).
    PinWorkspaces {
        state: FakeWorkspaces.on(page.cases.map((c, k) => ({
                    name: "SI-" + k
                })))
    }
    Component.onCompleted: {
        const marks = {};
        page.cases.forEach((c, k) => marks["SI-" + k] = {
                ids: (c.marks?.ids ?? []).map(id => id + 10 * k),
                specials: c.marks?.specials ?? [],
                mark: c.mark ?? "encase"
            });
        Sharing.fakeMarks = marks;
    }
    Component.onDestruction: Sharing.fakeMarks = null

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl

            Repeater {
                model: page.cases

                Column {
                    id: c
                    required property var modelData
                    required property int index
                    spacing: Look.space.sm

                    Text {
                        text: c.modelData.label
                        color: Theme.onSurfaceVariant
                        font.pixelSize: 12
                    }
                    Rectangle {
                        width: Look.barWidth + 2 * Look.barMargin + Look.barFillet + 100
                        height: 600
                        color: Theme.tertiaryContainer

                        BarContent {
                            // The weather node's item (indicator@1's fake).
                            indicatorFake: "weather"
                            x: Look.barMargin
                            y: Look.barMargin
                            width: Look.barWidth
                            height: parent.height - 2 * Look.barMargin
                            cfg: Object.assign({}, BarConfig.builtinDefault, {
                                position: "left",
                                corners: "all",
                                entries: c.modelData.entries
                            })
                            monitorName: "SI-" + c.index
                            indicators: Items.indicators(true, 0.54, false, [
                                {
                                    id: 1,
                                    kind: "speaker",
                                    label: "Speakers",
                                    active: true
                                }
                            ], null)
                            shareLook: c.modelData.look
                        }
                    }
                }
            }
        }

        Row {
            spacing: Look.space.xl

            Surface {
                width: card1.width + 2 * Look.padding
                height: card1.implicitHeight + 2 * Look.padding
                SharingCard {
                    id: card1
                    x: Look.padding
                    y: Look.padding
                    share: ({
                            monitors: ["DP-1", "DP-2"],
                            window: true,
                            full: ["DP-1"],
                            regions: ["DP-2"],
                            workspaces: ["3"],
                            windows: ["0x1"]
                        })
                }
            }
            Surface {
                width: card2.width + 2 * Look.padding
                height: card2.implicitHeight + 2 * Look.padding
                SharingCard {
                    id: card2
                    x: Look.padding
                    y: Look.padding
                    share: null
                }
            }

            Column {
                spacing: Look.space.md

                Rectangle {
                    width: 420
                    height: 90
                    color: Theme.tertiaryContainer
                    SharingTabContent {
                        x: parent.width - width - Look.space.xxl
                        label: "Sharing this screen"
                        pulse: false
                    }
                }
                Rectangle {
                    width: 420
                    height: 90
                    color: Theme.tertiaryContainer
                    SharingTabContent {
                        x: parent.width - width - Look.space.xxl
                        label: "Sharing DP-1"
                        pulse: false
                    }
                }
            }

            // The frame, a 1:4 screen each: a whole monitor (usable area
            // beside a 48 px bar), a region (dashed), a window.
            Repeater {
                model: [
                    {
                        label: "monitor / workspace",
                        frames: [
                            {
                                x: 12,
                                y: 0,
                                w: 628,
                                h: 360,
                                dashed: false
                            }
                        ]
                    },
                    {
                        label: "region (box unknown)",
                        frames: [
                            {
                                x: 12,
                                y: 0,
                                w: 628,
                                h: 360,
                                dashed: true
                            }
                        ]
                    },
                    {
                        label: "window",
                        frames: [
                            {
                                x: 140,
                                y: 60,
                                w: 300,
                                h: 200,
                                dashed: false
                            }
                        ]
                    }
                ]

                Column {
                    id: fc
                    required property var modelData
                    spacing: Look.space.sm

                    Text {
                        text: fc.modelData.label
                        color: Theme.onSurfaceVariant
                        font.pixelSize: 12
                    }
                    Rectangle {
                        width: 640
                        height: 360
                        color: Theme.tertiaryContainer

                        Rectangle {
                            width: 12
                            height: parent.height
                            color: Look.surfaceColor(Look.barLevel)
                        }
                        Rectangle {
                            visible: fc.modelData.label === "window"
                            x: 143
                            y: 63
                            width: 294
                            height: 194
                            radius: Look.radiusSmall
                            color: Theme.surface
                        }
                        SharingFrames {
                            anchors.fill: parent
                            frames: fc.modelData.frames
                        }
                    }
                }
            }
        }

        // A shared window's frame follows Hyprland's corners
        // and border, 1:1. The window: surface with its border in outline.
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
    }
}
