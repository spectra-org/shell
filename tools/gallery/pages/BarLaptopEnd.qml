import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/bar"

// The end of a laptop's bar as whole entries draw it: clock, then the
// status group (one pill: Wi-Fi, Bluetooth, battery, audio, nextcloud
// syncing, connect), one picture per state of the connect entry, each with
// three outputs: speakers, headphones muted, a TV. Fake radios, power,
// sync, outputs and devices; no services.
//   (states) one, three, low, ask, away
Page {
    id: page

    function st(c: string): var {
        return {
            connect: FakeConnect.info(c),
            nextcloud: FakeServices.nextcloudPart("syncing")
        };
    }
    readonly property var galleryStates: ({
            "one": st("one"),
            "three": st("three"),
            "low": st("low"),
            "ask": st("ask"),
            "away": st("away")
        })

    readonly property var cases: [
        {
            label: "speaker",
            kind: "speaker",
            muted: false
        },
        {
            label: "headphones-muted",
            kind: "headphones",
            muted: true
        },
        {
            label: "tv",
            kind: "tv",
            muted: false
        }
    ]

    Row {
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            Rectangle {
                id: c
                required property var modelData

                Component.onCompleted: Cells.add(Cells.variant + " " + modelData.label, this)
                width: Look.barWidth + 2 * Look.barMargin + 40
                height: 420
                color: Theme.tertiaryContainer

                Case {
                    states: ({
                            "indicator@1": Object.assign(FakeIndicators.audioState(0.54, c.modelData.muted, [
                                {
                                    id: 1,
                                    kind: c.modelData.kind,
                                    label: "Output",
                                    active: true
                                },
                                {
                                    id: 2,
                                    kind: "speaker",
                                    label: "Speakers",
                                    active: false
                                }
                            ]), FakeIndicators.radios(FakeRadios.net("connected"), false, FakeRadios.bt("main")), FakeIndicators.battery(FakeRadios.power))
                        })
                    BarContent {
                        x: Look.barMargin
                        y: Look.barMargin
                        width: Look.barWidth
                        height: parent.height - 2 * Look.barMargin
                        cfg: Object.assign({}, BarConfig.builtinDefault, {
                            position: "left",
                            corners: "round",
                            entries: ["spacer", "clock", "status", "audio", "nextcloud", "connect"]
                        })
                        monitorName: "eDP-1"
                    }
                }
            }
        }
    }
}
