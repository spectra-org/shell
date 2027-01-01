import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/sharing"
import "../shell/modules/bar"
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

    // A monitor per case (desk workspaces), its marks pinned in privacy@1.
    PinWorkspaces {
        state: FakeWorkspaces.on(page.cases.map((c, k) => ({
                    name: "SI-" + k
                })))
    }
    PinPrivacy {
        state: Object.assign({}, FakePrivacy.live, {
            marks: page.cases.map((c, k) => ({
                        monitor: "SI-" + k,
                        mark: c.mark ?? "encase",
                        ids: (c.marks?.ids ?? []).map(id => id + 10 * k),
                        specials: c.marks?.specials ?? []
                    }))
        })
    }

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
        ShareWindowFrames {}
    }
}
