import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/connect"

// The bar's phone entry (PB1) in the mockup's states: reachable, low (14 %,
// peach), charging (primary), away (mobile_off, outline), a pairing
// request (yellow dot), 3 unread (primary dot), a new phone asking, two
// unpaired in reach (outlined glyph), our request open. Fake phone (FakeConnect), no service.
Page {
    id: page

    readonly property var cases: ["ok", "low", "charging", "away", "pairing", "msg", "new", "unpaired", "requested"]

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
                    text: "PB1 " + c.modelData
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
                                info: FakeConnect.info(c.modelData)
                            }
                            BarClock {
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
