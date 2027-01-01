import QtQuick
import ".."
import "../blocks"
import "../../../core"

// A level as a ring, its symbol in the middle; on a disc for `discs`.
// Named (BO1, KB): the name and value to its left. A level in up to 10 steps
// has its ring split into them.
Item {
    id: cell

    required property var entry

    readonly property int box: entry.vertical ? Look.osdRing : Look.osdRingRow
    readonly property int inset: entry.vertical ? Look.osdRingInset : Look.osdRingInsetRow
    readonly property int side: entry.labelWidth > 0 ? entry.labelWidth + Look.space.sm : 0
    readonly property bool segments: entry.steps > 0 && entry.steps <= 10
    implicitWidth: box + side
    implicitHeight: box

    Column {
        visible: cell.entry.name !== ""
        anchors.right: disc.left
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        width: cell.entry.labelWidth

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignRight
            role: "bodyStrong"
            elide: Text.ElideRight
            text: cell.entry.name
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignRight
            role: "bodySmall"
            tabular: true
            color: Theme.onSurfaceVariant
            text: cell.entry.valueText
        }
    }

    Item {
        id: disc
        anchors.right: parent.right
        width: cell.box
        height: cell.box

        Surface {
            anchors.fill: parent
            visible: cell.entry.look === "discs"
            radius: Look.radiusFull
            floating: true
        }

        Ring {
            anchors.centerIn: parent
            visible: !cell.segments
            size: cell.box - 2 * cell.inset
            thickness: Look.osdRingThickness
            value: cell.entry.value
            accent: cell.entry.accent
        }
        SegmentRing {
            anchors.centerIn: parent
            visible: cell.segments
            size: cell.box - 2 * cell.inset
            thickness: Look.osdRingThickness
            steps: cell.entry.steps
            lit: Math.round(cell.entry.value * cell.entry.steps)
            accent: cell.entry.accent
        }

        Icon {
            anchors.centerIn: parent
            name: cell.entry.symbol
            size: cell.entry.vertical ? Look.osdRingIcon : Look.osdRingIconRow
            filled: cell.entry.steps === 0 || !cell.entry.off
            color: cell.entry.accent
            opacity: cell.entry.numberShown ? 0 : 1

            Behavior on opacity {
                EffectsAnim {}
            }
        }

        Label {
            anchors.centerIn: parent
            role: cell.entry.vertical ? Look.osdNumberRole : Look.osdNumberRoleRow
            tabular: true
            color: cell.entry.accent
            text: String(Math.round(cell.entry.value * 100))
            opacity: cell.entry.numberShown ? 1 : 0

            Behavior on opacity {
                EffectsAnim {}
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: cell.entry.toggles ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: cell.entry.toggle()
            onWheel: w => {
                const dir = Math.sign(w.angleDelta.y);
                if (dir !== 0)
                    cell.entry.step(dir);
            }
        }
    }
}
