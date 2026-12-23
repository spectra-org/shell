import QtQuick
import "../../../core"
import "../../../modules/plugins"
import ".."
import "../blocks"

// A plugin window's content (185 PY1): the header (glyph tile, title, the
// plugin's name), then its `window` slot filling the rest; a slot that
// failed shows why (its reason also in Settings › Plugins).
//   name, icon, title
Surface {
    id: root

    property string name: ""
    property string icon: "extension"
    property string title: ""

    radius: 0
    bordered: false

    Row {
        id: head
        x: Look.space.xl
        y: Look.space.lg
        height: Look.control.lg
        spacing: Look.space.md

        Rectangle {
            width: Look.control.lg
            height: width
            radius: Look.radiusSmall
            color: Theme.secondaryContainer
            Icon {
                anchors.centerIn: parent
                name: root.icon
                size: Look.icon.lg
                color: Theme.onSecondaryContainer
            }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Label {
                role: "title"
                text: root.title
            }
            Row {
                spacing: Look.space.xs
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "extension"
                    size: Look.icon.sm
                    color: Theme.outline
                }
                Label {
                    role: "bodySmall"
                    color: Theme.outline
                    text: root.name
                }
            }
        }
    }

    // The header's empty space moves the window when the desktop draws no title bar; the window's own buttons at its end.
    WindowDragArea {
        width: root.width
        height: head.y + head.height + Look.space.lg
    }
    WindowControls {
        x: root.width - Look.space.xl - width
        y: head.y + (head.height - height) / 2
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.topMargin: head.y + head.height + Look.space.lg
        clip: true

        PluginSlot {
            id: slot
            name: root.name
            slot: "window"
            host: body
        }
        Binding {
            target: slot.item
            property: "width"
            value: body.width
            when: slot.item !== null
        }
        Binding {
            target: slot.item
            property: "height"
            value: body.height
            when: slot.item !== null
        }
        Column {
            anchors.centerIn: parent
            visible: slot.failed
            spacing: Look.space.sm
            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: "extension_off"
                size: Look.launcherEmptyIcon
                color: Theme.error
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                role: "bodySmall"
                color: Theme.onSurfaceVariant
                text: slot.error
            }
        }
    }
}
