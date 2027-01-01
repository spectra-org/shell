import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/radios"

// A popout at real scale beside a stub of the bar with the status pill
// (gallery): `card` is the popout's content component; `net`, `bt`, `pair`
// (pairing@1's) and `airplane` the contract states of this frame.
Column {
    id: root

    property string label: ""
    property Component card: null
    property var net: FakeRadios.net("connected")
    property var bt: FakeRadios.bt("main")
    property var pair: null
    property bool airplane: false
    readonly property var states: ({
            "indicator@1": Object.assign(FakeIndicators.radios(root.net, root.airplane, root.bt), FakeIndicators.battery(FakeRadios.power)),
            "network@1": root.net,
            "bluetooth@1": root.bt,
            "pairing@1": {
                pairing: root.pair
            },
            "radios@1": FakeRadios.radios(root.airplane, root.net, root.bt)
        })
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

            Case {
                id: status
                states: root.states
                StatusEntry {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Look.space.xl
                }
            }
        }

        Case {
            states: root.states
            BarPopoutBody {
                x: Look.barWidth + 2 * Look.barMargin
                width: parent.width - Look.barWidth - 2 * Look.barMargin
                height: parent.height
                shown: true
                anchorY: bar.y + (status.item?.y ?? 0) + Look.barWsSlot
                content: root.card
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
