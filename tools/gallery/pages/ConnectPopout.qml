import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/connect"

// The connect popout (PP1) beside a bar edge with the connect entry:
// reachable, a pairing request (a tablet asks), away (last seen 12 min
// ago, actions off), low and charging; nothing paired: a new phone asks,
// two in reach with Pair, our request open (the key, Cancel). Fake phone (FakeConnect).
Page {
    id: page

    readonly property var cases: ["ok", "pairing", "away", "low", "charging", "new", "unpaired", "requested"]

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
                    text: "PP1 " + c.modelData
                }

                Rectangle {
                    width: Look.barWidth + 2 * Look.barMargin + Look.barPopoutMaxWidth + Look.space.lg
                    height: 640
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
                            }
                        }
                    }
                }
            }
        }
    }
}
