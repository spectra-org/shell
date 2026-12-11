pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The frame's rail: a heading and every page as a row, fixed from the
// start. The current one tinted, done ones ticked green, skipped ones a
// dash, ones passed by themselves ticked with why ("Ethernet"). Children
// go to its foot (the welcome: Skip all and the Esc hint).
//   icon, title: the heading
//   rows: [{id, icon, title, mark ("current"|"done"|"auto"|"skip"|""),
//          note}]
//   picked(id)
Rectangle {
    id: root

    property string icon: ""
    property string title: ""
    property var rows: []
    default property alias foot: footer.data

    signal picked(string id)

    color: Look.surfaceColor("low")

    // Square on the right, where it meets the page; the left corners follow
    // the card's (`radius`).
    Rectangle {
        anchors.right: parent.right
        width: root.radius
        height: parent.height
        color: root.color
    }

    Row {
        id: heading
        x: Look.space.xl
        y: Look.space.xl
        spacing: Look.space.sm

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.icon
            size: Look.icon.md
            color: Theme.primary
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "title"
            text: root.title
        }
    }

    Column {
        id: list
        anchors.top: heading.bottom
        anchors.topMargin: Look.space.lg
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Look.space.md
        spacing: Look.space.xs

        Repeater {
            model: root.rows

            ListRow {
                id: row
                required property var modelData
                readonly property string mark: modelData.mark ?? ""
                readonly property bool on: mark === "current"
                readonly property bool ticked: mark === "done" || mark === "auto"
                width: list.width
                implicitHeight: PanelLook.railRow
                radius: Look.radiusSmall
                selected: on
                Accessible.name: modelData.title
                onClicked: root.picked(modelData.id)

                Icon {
                    id: glyph
                    x: Look.space.md
                    anchors.verticalCenter: parent.verticalCenter
                    name: row.on ? row.modelData.icon : row.ticked ? "check_circle" : row.mark === "skip" ? "remove" : row.modelData.icon
                    size: Look.icon.md
                    filled: row.on
                    color: row.on ? Theme.primary : row.ticked ? Theme.green : Theme.outline
                }
                Label {
                    anchors.left: glyph.right
                    anchors.leftMargin: Look.space.md
                    anchors.right: note.left
                    anchors.rightMargin: Look.space.sm
                    anchors.verticalCenter: parent.verticalCenter
                    role: row.on ? "bodyStrong" : "body"
                    elide: Text.ElideRight
                    color: row.on ? row.fg : row.mark === "skip" || row.mark === "auto" ? Theme.outline : Theme.onSurfaceVariant
                    text: row.modelData.title
                }
                Label {
                    id: note
                    anchors.right: parent.right
                    anchors.rightMargin: Look.space.md
                    anchors.verticalCenter: parent.verticalCenter
                    role: "caption"
                    color: Theme.outline
                    text: row.modelData.note ?? ""
                }
            }
        }
    }

    Column {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Look.space.lg
        spacing: Look.space.sm
    }
}
