import QtQuick
import "../../../core"
import ".."
import "../blocks"

// A page that has nothing to show now (its service isn't running, hidden
// while sharing): its glyph, a title and a quiet line, centred in the band.
//   icon, title, text
Item {
    id: root

    property string icon: ""
    property string title: ""
    property string text: ""
    readonly property bool fill: true

    implicitHeight: column.implicitHeight

    Column {
        id: column
        anchors.centerIn: parent
        width: parent.width - 2 * Look.space.xxl
        spacing: Look.space.md

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: root.icon
            size: Look.icon.xl
            color: Theme.outlineVariant
        }
        Label {
            visible: root.title !== ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            role: "title"
            text: root.title
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            role: "body"
            color: Theme.outline
            text: root.text
        }
    }
}
