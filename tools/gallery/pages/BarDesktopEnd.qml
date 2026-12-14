import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/bar"

// The end of a wired desktop's bar: status without Wi-Fi
// (`status.icons = ["bluetooth", "battery"]`) and no battery, so the pill
// shows Bluetooth, or nothing on a desktop without it; audio,
// nextcloud and connect share the pill either way. Fake radios, sync and
// devices; no services.
Page {
    id: page

    readonly property var galleryState: ({
            connect: FakeConnect.info("one"),
            nextcloud: FakeServices.nextcloudPart("syncing"),
            power: FakeRadios.noBattery
        })

    Row {
        spacing: Look.space.xl

        Repeater {
            model: ["bluetooth-on", "no-bluetooth"]

            Rectangle {
                id: c
                required property string modelData

                Component.onCompleted: Cells.add(Cells.variant + " " + modelData, this)
                width: Look.barWidth + 2 * Look.barMargin + 40
                height: 360
                color: Theme.tertiaryContainer

                BarContent {
                    x: Look.barMargin
                    y: Look.barMargin
                    width: Look.barWidth
                    height: parent.height - 2 * Look.barMargin
                    cfg: Object.assign({}, BarConfig.builtinDefault, {
                        position: "left",
                        corners: "round",
                        entries: ["spacer", "status", "audio", "nextcloud", "connect", "clock"],
                        status: {
                            icons: ["bluetooth", "battery"]
                        }
                    })
                    monitorName: "DP-1"
                    sinkReady: true
                    volume: 0.54
                    audioOutputs: [
                        {
                            id: 1,
                            kind: "speaker",
                            label: "Speakers",
                            active: true
                        }
                    ]
                    statusFake: ({
                            net: FakeRadios.net("eth"),
                            bt: c.modelData === "bluetooth-on" ? FakeRadios.bt("main") : Object.assign({}, FakeRadios.bt("off"), {
                                present: false
                            }),
                            airplane: false,
                            power: FakeRadios.noBattery
                        })
                }
            }
        }
    }
}
