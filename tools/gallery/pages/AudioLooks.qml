import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// Bar audio: the five looks, each in five states with fake outputs:
// speakers (54 %), headset (65 %), muted (speakers, headset), a TV of three
// outputs (30 %), one output only, no sink.
Page {
    id: page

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
    readonly property var tv: ({
            id: 3,
            kind: "tv",
            label: "HDMI"
        })
    function outs(activeId, list) {
        return list.map(o => Object.assign({}, o, {
                active: o.id === activeId
            }));
    }
    readonly property var states: [
        {
            label: "Speakers",
            ready: true,
            volume: 0.54,
            muted: false,
            outputs: outs(1, [speakers, headset])
        },
        {
            label: "Headset",
            ready: true,
            volume: 0.65,
            muted: false,
            outputs: outs(2, [speakers, headset])
        },
        {
            label: "Muted",
            ready: true,
            volume: 0.54,
            muted: true,
            outputs: outs(1, [speakers, headset])
        },
        {
            label: "Muted HS",
            ready: true,
            volume: 0.65,
            muted: true,
            outputs: outs(2, [speakers, headset])
        },
        {
            label: "TV",
            ready: true,
            volume: 0.3,
            muted: false,
            outputs: outs(3, [speakers, headset, tv])
        },
        {
            label: "One",
            ready: true,
            volume: 0.54,
            muted: false,
            outputs: outs(1, [speakers])
        },
        {
            label: "None",
            ready: false,
            volume: 0,
            muted: false,
            outputs: []
        }
    ]
    readonly property var looks: ["ring", "output", "outputs", "bar", "volume"]

    Row {
        spacing: Look.space.xxl

        Repeater {
            model: page.looks

            Column {
                id: c
                required property string modelData
                spacing: Look.space.sm

                Label {
                    role: "label"
                    text: c.modelData
                }

                Row {
                    spacing: Look.space.sm

                    Repeater {
                        model: page.states

                        Column {
                            id: s
                            required property var modelData
                            spacing: Look.space.xs

                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                role: "caption"
                                text: s.modelData.label
                            }
                            Surface {
                                width: Look.barWidth
                                height: 140
                                level: Look.barLevel
                                radius: Look.barFloating ? Look.radiusFull : Look.radiusSmall

                                BarAudio {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: Look.barPadding + Look.space.sm
                                    cfg: ({
                                            step: 0.05,
                                            max: 1.0,
                                            look: c.modelData,
                                            icons: {},
                                            skip: []
                                        })
                                    sinkReady: s.modelData.ready
                                    volume: s.modelData.volume
                                    muted: s.modelData.muted
                                    outputs: s.modelData.outputs
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
