import QtQuick
import "../../../core"
import ".."
import "../blocks"

// A small typed number in a pill (the position's x and y): Enter or
// leaving the field sends it.
//   prefix, value; edited(value)
Rectangle {
    id: root

    property string prefix: ""
    property int value: 0

    signal edited(int value)

    implicitWidth: Look.control.lg + Look.control.md
    implicitHeight: Look.control.sm
    radius: Look.radiusSmall
    color: Theme.surface
    border.width: input.activeFocus ? Look.stroke.ring : 0
    border.color: Theme.primary

    Label {
        id: lead
        anchors.verticalCenter: parent.verticalCenter
        x: Look.space.md
        role: "body"
        color: Theme.outline
        text: root.prefix
    }
    TextInput {
        id: input
        anchors.left: lead.right
        anchors.leftMargin: Look.space.xs
        anchors.right: parent.right
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        font.family: Look.fontFamily
        font.pixelSize: Look.type.body.size
        color: Theme.onSurface
        selectByMouse: true
        validator: IntValidator {
            bottom: -32768
            top: 32767
        }
        text: root.value
        onEditingFinished: if (acceptableInput && Number(text) !== root.value)
            root.edited(Number(text))
    }
}
