import QtQuick
import "../../../core"
import ".."
import "../blocks"

// A page not built yet: its glyph and a quiet line, centred in the band.
Item {
    id: root

    property string icon: ""
    readonly property bool fill: true

    implicitHeight: column.implicitHeight

    Column {
        id: column
        anchors.centerIn: parent
        spacing: Look.space.md

        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: root.icon
            size: Look.icon.xl
            color: Theme.outlineVariant
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            role: "body"
            color: Theme.outline
            text: "This page comes in a later step."
        }
    }
}
