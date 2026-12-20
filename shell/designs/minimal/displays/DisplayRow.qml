import QtQuick
import "../../../core"
import ".."
import "../blocks"

// One option row of the Displays page: its name (and a quiet line under
// it) on the left, its control (the children) on the right.
//   label, sub
Item {
    id: root

    property string label: ""
    property string sub: ""
    default property alias control: slot.data

    width: parent?.width ?? 0
    height: Look.control.lg - Look.space.xs
    // Over the rows below while its drop-down is open.
    readonly property bool raised: slot.children.some(c => c.open === true)
    z: raised ? 10 : 0

    Column {
        anchors.left: parent.left
        anchors.leftMargin: Look.space.md
        anchors.right: slot.left
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter

        Label {
            width: parent.width
            role: "body"
            elide: Text.ElideRight
            text: root.label
        }
        Label {
            visible: root.sub !== ""
            width: parent.width
            role: "caption"
            color: Theme.outline
            elide: Text.ElideRight
            text: root.sub
        }
    }
    Row {
        id: slot
        anchors.right: parent.right
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.xs
    }
}
