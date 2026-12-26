import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/radios"
import "fakeItems.js" as Items

// A popout at real scale beside a stub of the bar with the status pill
// (gallery): `card` is the popout's content component; `net`, `bt`,
// `airplane` the pill's fake states.
Column {
    id: root

    property string label: ""
    property Component card: null
    property var net: FakeRadios.net("connected")
    property var bt: FakeRadios.bt("main")
    property bool airplane: false
    property int boxHeight: 560

    spacing: Look.space.sm

    Label {
        role: "caption"
        text: root.label
    }

    Rectangle {
        width: Look.barWidth + 2 * Look.barMargin + Look.barPopoutMaxWidth + Look.space.lg
        height: root.boxHeight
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

            StatusEntry {
                id: entry
                anchors.horizontalCenter: parent.horizontalCenter
                y: Look.space.xl
                indicators: Items.wifi(root.net, root.airplane)
                bt: root.bt
                airplane: root.airplane
                power: FakeRadios.power
            }
        }

        BarPopoutBody {
            x: Look.barWidth + 2 * Look.barMargin
            width: parent.width - Look.barWidth - 2 * Look.barMargin
            height: parent.height
            shown: true
            anchorY: bar.y + entry.y + Look.barWsSlot
            content: root.card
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
