import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/connect"

// The connect menu (CM2, 175) beside a bar edge with the connect entry:
// three in reach and the TV away (the Pixel selected), a tablet asking to
// pair, none in reach; nothing paired: two in reach with Pair, a new phone
// asks, our request open. Pinned: the key hints. ConnectMenuStates: the
// rest. Fake devices (FakeConnect).
Page {
    id: page

    property var cases: ["three", "ask", "away", "unpaired", "new", "requested"]
    property var selected: ({})
    property bool pinned: true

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
                    text: "CM2 " + c.modelData
                }

                Rectangle {
                    width: Look.barWidth + 2 * Look.barMargin + Look.barPopoutMaxWidth + Look.space.lg
                    height: 720
                    radius: Look.radiusSmall
                    color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
                    clip: true

                    Surface {
                        id: bar
                        x: Look.barMargin
                        y: Look.barMargin
                        width: Look.barWidth
                        height: parent.height - 2 * Look.barMargin
                        level: Look.barLevel
                        radius: Look.barFloating ? Look.radiusFull : 0

                        ConnectBarEntry {
                            id: entry
                            width: parent.width
                            y: parent.height - 120
                            info: FakeConnect.info(c.modelData)
                        }
                    }

                    BarPopoutBody {
                        x: Look.barWidth + 2 * Look.barMargin
                        width: parent.width - Look.barWidth - 2 * Look.barMargin
                        height: parent.height
                        shown: true
                        anchorY: bar.y + entry.y + entry.height / 2
                        content: Component {
                            ConnectPopoutContent {
                                info: FakeConnect.info(c.modelData)
                                now: FakeConnect.now
                                pinned: page.pinned
                                selected: page.selected[c.modelData] ?? -1
                            }
                        }
                    }
                }
            }
        }
    }
}
