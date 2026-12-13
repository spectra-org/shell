import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"

// A search hit no page shows, opened in place under it in the rail: the
// read-only row (SettingsConfigRows) stacked to fit the rail's width:
// the value, the option's name to change it, and Copy.
//   row: {value, set, name} (Settings.optionRow)
Rectangle {
    id: root

    property var row: null

    height: content.height + 2 * Look.space.sm
    radius: Look.radiusSmall
    color: Theme.surfaceContainerLowest
    border.width: 1
    border.color: Theme.outlineVariant

    Column {
        id: content
        x: Look.space.md
        y: Look.space.sm
        width: parent.width - 2 * Look.space.md
        spacing: Look.space.xs

        Row {
            width: parent.width
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "lock"
                size: Look.icon.sm
                color: Theme.outline
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Look.icon.sm - Look.space.sm
                role: "body"
                elide: Text.ElideRight
                color: root.row?.set ? Theme.onSurface : Theme.onSurfaceVariant
                text: root.row?.value ?? ""
            }
        }
        Item {
            width: parent.width
            height: Math.max(name.implicitHeight, copy.height)

            Label {
                id: name
                anchors.left: parent.left
                anchors.right: copy.left
                anchors.rightMargin: Look.space.xs
                anchors.verticalCenter: parent.verticalCenter
                role: "caption"
                font.family: "monospace"
                wrapMode: Text.WrapAnywhere
                color: Theme.onSurfaceVariant
                text: root.row?.name ?? ""
            }
            IconButton {
                id: copy
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                kind: "plain"
                size: "sm"
                icon: "content_copy"
                accessibleName: "Copy " + (root.row?.name ?? "")
                onClicked: Welcome.copy(root.row.name)
            }
        }
    }
}
