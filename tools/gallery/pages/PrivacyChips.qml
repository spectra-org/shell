import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/privacy"
import "../shell/modules/bar"
import "fakeItems.js" as Items

// The privacy entry (049 PC2, docs/designs/mockups/PrivacyChips2): bars with
// the "privacy" entry in the board's six states (idle with show = "always",
// mic in use, mic blocked, blocked while an app has it, camera and mic, a
// share with both and something shown), then the card in three states.
Page {
    id: page

    PinWorkspaces {}

    readonly property var entries: ["workspaces", "spacer", "privacy", "modes", "clock", "audio"]
    readonly property var cases: [
        {
            label: "idle, show = always",
            show: "always",
            fake: "idle"
        },
        {
            label: "mic in use",
            fake: "mic"
        },
        {
            label: "mic blocked",
            fake: "blocked"
        },
        {
            label: "blocked, app has it",
            fake: "blocked-used"
        },
        {
            label: "camera + mic",
            fake: "camera-mic"
        },
        {
            label: "share + both",
            modes: ["sharing"],
            fake: "share"
        }
    ]

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl

            Repeater {
                model: page.cases

                Column {
                    id: c
                    required property var modelData
                    spacing: Look.space.sm

                    Text {
                        text: c.modelData.label
                        color: Theme.onSurfaceVariant
                        font.pixelSize: 12
                    }
                    Rectangle {
                        Component.onCompleted: Cells.add(c.modelData.label, this)
                        width: Look.barWidth + 2 * Look.barMargin + Look.barFillet + 60
                        height: 560
                        color: Theme.tertiaryContainer

                        BarContent {
                            x: Look.barMargin
                            y: Look.barMargin
                            width: Look.barWidth
                            height: parent.height - 2 * Look.barMargin
                            cfg: Object.assign({}, BarConfig.builtinDefault, {
                                position: "left",
                                corners: "all",
                                entries: page.entries,
                                privacy: {
                                    show: c.modelData.show ?? "used"
                                }
                            })
                            monitorName: "DP-1"
                            indicators: Items.indicators(true, 0.54, false, [
                                {
                                    id: 1,
                                    kind: "speaker",
                                    label: "Speakers",
                                    active: true
                                }
                            ], null)
                            modes: c.modelData.modes ?? []
                            shareLook: "chip"
                            viewFakes: ({
                                    "privacy@1": c.modelData.fake
                                })
                        }
                    }
                }
            }
        }

        Row {
            spacing: Look.space.xl

            Repeater {
                model: [
                    {
                        share: true,
                        micApps: ["Vesktop", "Firefox"],
                        micBlocked: false,
                        reMuted: 0,
                        cameraApps: ["zoom"]
                    },
                    {
                        share: false,
                        micApps: ["Vesktop"],
                        micBlocked: true,
                        reMuted: 1,
                        cameraApps: []
                    },
                    {
                        share: false,
                        micApps: [],
                        micBlocked: false,
                        reMuted: 0,
                        cameraApps: []
                    }
                ]

                Surface {
                    id: s
                    required property var modelData
                    width: card.width + 2 * Look.padding
                    height: card.implicitHeight + 2 * Look.padding

                    PrivacyCard {
                        id: card
                        x: Look.padding
                        y: Look.padding
                        share: s.modelData.share
                        micApps: s.modelData.micApps
                        micAppIds: ({})
                        micBlocked: s.modelData.micBlocked
                        reMuted: s.modelData.reMuted
                        cameraApps: s.modelData.cameraApps
                        toggleMic: () => {}
                    }
                }
            }
        }
    }
}
