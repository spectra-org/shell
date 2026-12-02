import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/privacy"
import "../shell/modules/bar"

// The privacy entry (049 PC2, docs/designs/mockups/PrivacyChips2): bars with
// the "privacy" entry in the board's six states (idle with show = "always",
// mic in use, mic blocked, blocked while an app has it, camera and mic, a
// share with both and something shown), then the card in three states.
Page {
    id: page

    readonly property var entries: ["workspaces", "spacer", "privacy", "modes", "clock", "audio"]
    readonly property var cases: [
        {
            label: "idle, show = always",
            show: "always",
            fake: {}
        },
        {
            label: "mic in use",
            fake: {
                micApps: ["Vesktop"]
            }
        },
        {
            label: "mic blocked",
            fake: {
                micBlocked: true
            }
        },
        {
            label: "blocked, app has it",
            fake: {
                micApps: ["Vesktop"],
                micBlocked: true
            }
        },
        {
            label: "camera + mic",
            fake: {
                micApps: ["Vesktop"],
                cameraApps: ["zoom"]
            }
        },
        {
            label: "share + both",
            modes: ["sharing"],
            fake: {
                micApps: ["Vesktop"],
                cameraApps: ["zoom"],
                shareShown: true
            }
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
                            sinkReady: true
                            volume: 0.54
                            muted: false
                            audioOutputs: [
                                {
                                    id: 1,
                                    kind: "speaker",
                                    label: "Speakers",
                                    active: true
                                }
                            ]
                            workspaceSlots: Fake.workspaceSlots
                            workspaceSpecial: ""
                            modes: c.modelData.modes ?? []
                            shareLook: "chip"
                            privacyFake: Object.assign({
                                micApps: [],
                                micBlocked: false,
                                cameraApps: [],
                                shareShown: false
                            }, c.modelData.fake)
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
