import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/platform"
import "../shell/designs/minimal/phone"

// The bar's connect entry, CE2 (`[connect.bar] look = "devices"`, 175): the
// devices glyph; a yellow dot for a pairing request, else a primary one for
// unread; a peach dot when one is low; dim with none in reach; the outlined
// glyph with only strangers.
// Fake devices (FakeConnect), no service. ConnectBarMain: the same as CE1.
Page {
    id: page

    property bool main: false
    readonly property var cases: ["one", "three", "low", "unread", "ask", "laptop", "away", "unpaired", "new"]

    Row {
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            Column {
                id: c
                required property string modelData
                spacing: Look.space.sm

                Label {
                    role: "caption"
                    text: (page.main ? "CE1 " : "CE2 ") + c.modelData
                }

                Rectangle {
                    width: Look.barWidth + 2 * Look.barMargin + Look.space.xl
                    height: 200
                    radius: Look.radiusSmall
                    color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
                    clip: true

                    Surface {
                        x: Look.barMargin
                        y: Look.barMargin
                        width: Look.barWidth
                        height: parent.height - 2 * Look.barMargin
                        level: Look.barLevel
                        radius: Look.barFloating ? Look.radiusFull : 0

                        Column {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Look.barPadding
                            width: parent.width
                            spacing: Look.barGap

                            ConnectBarEntry {
                                width: parent.width
                                info: page.main ? FakeConnect.main(c.modelData) : FakeConnect.info(c.modelData)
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
            }
        }
    }
}
