import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/platform"
import "../shell/designs/minimal/plugins"

// A command module in the bar (184 PG3), one picture per state of the
// fake VPN module (FakePlugins): its entry (glyph over the short label) and
// its popout open beside a bar (the text, the tooltip, the menu's configs).
// "connecting": busy, the picked row spinning; "sharing": private, the
// label and the rows hidden; "failed": the module stopped, the entry gone
// (PE2; Settings › Plugins says why).
//   (states) connected, connecting, off, sharing, failed
Page {
    id: page

    readonly property var galleryStates: ({
            "connected": {
                plugins: FakePlugins.info("connected")
            },
            "connecting": {
                plugins: FakePlugins.info("connecting")
            },
            "off": {
                plugins: FakePlugins.info("off")
            },
            "sharing": Object.assign(FakeModes.sharing({}, {}), {
                plugins: FakePlugins.info("connected")
            }),
            "failed": {
                plugins: FakePlugins.info("")
            }
        })

    component Frame: Rectangle {
        width: Look.barWidth + 2 * Look.barMargin
        height: 360
        radius: Look.radiusSmall
        color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
        clip: true
    }

    Column {
        spacing: Look.space.sm

        Label {
            role: "caption"
            text: Cells.variant + " · entry · popout"
        }
        Row {
            spacing: Look.space.lg
            Component.onCompleted: Cells.add(Cells.variant, this)

            Frame {
                Surface {
                    x: Look.barMargin
                    y: Look.barMargin
                    width: Look.barWidth
                    height: parent.height - 2 * Look.barMargin
                    level: Look.barLevel
                    radius: Look.barFloating ? Look.radiusFull : 0

                    Column {
                        y: 100
                        width: parent.width
                        spacing: Look.barGap

                        CustomEntry {
                            width: parent.width
                            name: "vpn"
                            visible: !empty
                        }
                        ViewSlot {
                            view: "clock"
                            slot: "bar"
                            width: parent.width
                            cfg: ({
                                    format: "hh\nmm"
                                })
                        }
                    }
                }
            }
            Rectangle {
                width: Look.barPopoutMaxWidth + Look.space.lg
                height: 360
                radius: Look.radiusSmall
                color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
                clip: true

                BarPopoutBody {
                    id: popout
                    anchors.fill: parent
                    shown: Cells.variant !== "failed"
                    anchorY: 140
                    content: Component {
                        CustomMenu {
                            name: "vpn"
                            // The row picked a moment ago (page state, as a click leaves it).
                            Component.onCompleted: if (Cells.variant === "connecting")
                                Qt.callLater(() => picked = 1)
                        }
                    }
                }
            }
        }
    }
}
