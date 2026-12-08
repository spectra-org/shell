import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The audio popout with fake outputs and inputs (no PipeWire): the
// bar edge with the audio entry and the popout beside it. Cases: all
// sections (speakers 54 %, mic 80 %), a subset (outputs and volume only,
// headset active), one output and one input, muted output and mic in
// another order (mic first), a right bar; two pinned (the pin badge).
Page {
    id: page

    function outs(activeId, list) {
        return list.map(o => Object.assign({}, o, {
                active: o.id === activeId
            }));
    }
    readonly property var speakers: ({
            id: 1,
            kind: "speaker",
            label: "Speakers"
        })
    readonly property var headset: ({
            id: 2,
            kind: "headphones",
            label: "Headset"
        })
    readonly property var hdmi: ({
            id: 3,
            kind: "tv",
            label: "GPU HDMI / DisplayPort 1 Output"
        })
    readonly property var headsetMic: ({
            id: 4,
            kind: "headphones",
            label: "Headset microphone"
        })
    readonly property var webcam: ({
            id: 5,
            kind: "speaker",
            label: "Webcam"
        })
    readonly property var all: ["outputs", "volume", "inputs", "mic"]

    readonly property var cases: [
        {
            label: "all sections; pinned (clicked)",
            pinned: true,
            sections: all,
            outputs: outs(1, [speakers, headset]),
            inputs: outs(4, [headsetMic]),
            volume: 0.54,
            muted: false,
            mic: 0.8,
            micMuted: false,
            right: false
        },
        {
            label: "outputs, volume only; headset",
            sections: ["outputs", "volume"],
            outputs: outs(2, [speakers, headset, hdmi]),
            inputs: [],
            volume: 0.65,
            muted: false,
            mic: 0,
            micMuted: false,
            right: false
        },
        {
            label: "one output, one input",
            sections: all,
            outputs: outs(1, [speakers]),
            inputs: outs(4, [headsetMic]),
            volume: 0.54,
            muted: false,
            mic: 0.48,
            micMuted: false,
            right: false
        },
        {
            label: "muted; mic first",
            sections: ["mic", "inputs", "outputs", "volume"],
            outputs: outs(1, [speakers, headset]),
            inputs: outs(4, [headsetMic, webcam]),
            volume: 0.54,
            muted: true,
            mic: 0.8,
            micMuted: true,
            right: false
        },
        {
            label: "right bar, no inputs; pinned",
            pinned: true,
            sections: all,
            outputs: outs(2, [speakers, headset]),
            inputs: [],
            volume: 0.3,
            muted: false,
            mic: 0,
            micMuted: false,
            right: true
        }
    ]

    readonly property int boxWidth: Look.barWidth + 2 * Look.barMargin + Look.barPopoutMaxWidth + Look.space.lg
    readonly property int boxHeight: 460

    Grid {
        columns: 3
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            Column {
                id: c
                required property var modelData
                readonly property var cfg: ({
                        step: 0.05,
                        max: 1.0,
                        look: "ring",
                        icons: {},
                        skip: [],
                        skip_inputs: [],
                        popout: {
                            enable: true,
                            open: "hover",
                            sections: c.modelData.sections
                        }
                    })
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
                        x: c.modelData.right ? parent.width - width - Look.barMargin : Look.barMargin
                        y: Look.barMargin
                        width: Look.barWidth
                        height: parent.height - 2 * Look.barMargin
                        level: Look.barLevel
                        radius: Look.barFloating ? Look.radiusFull : 0

                        BarAudio {
                            id: entry
                            anchors.left: parent.left
                            anchors.right: parent.right
                            y: parent.height - 120
                            cfg: c.cfg
                            sinkReady: true
                            volume: c.modelData.volume
                            muted: c.modelData.muted
                            outputs: c.modelData.outputs
                        }
                    }

                    BarPopoutBody {
                        x: c.modelData.right ? 0 : Look.barWidth + 2 * Look.barMargin
                        width: parent.width - Look.barWidth - 2 * Look.barMargin
                        height: parent.height
                        shown: true
                        atRight: c.modelData.right
                        pinned: c.modelData.pinned ?? false
                        anchorY: bar.y + entry.y + entry.height / 2
                        content: Component {
                            BarAudioMenu {
                                cfg: c.cfg
                                sinkReady: true
                                volume: c.modelData.volume
                                muted: c.modelData.muted
                                sourceReady: c.modelData.inputs.length > 0
                                micVolume: c.modelData.mic
                                micMuted: c.modelData.micMuted
                                outputs: c.modelData.outputs
                                inputs: c.modelData.inputs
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
