pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/settings"
import "../../../modules/welcome"
import ".."
import "../blocks"

// The board's read-only config rows (CF): under a "Set in your config"
// line, per option a lock, its label, the value (the daemon's view of
// config.toml, else the default; an app's file only named), the option's
// name to change it (home-manager's with a Nix config, else the TOML key;
// elided from the left so its end stays readable) and Copy. No switch: the
// config is changed in Nix. A search hit's row is tinted.
//   page: whose rows (options.json's `pages`, plus a search hit for it)
//   title: the line above them
Column {
    id: root

    property string page: ""
    property string title: "Set in your config"
    readonly property var rows: Settings.configRows(page)

    visible: rows.length > 0
    spacing: Look.space.sm

    Item {
        width: parent.width
        height: Look.control.sm

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "description"
                size: Look.icon.sm
                color: Theme.outline
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "caption"
                color: Theme.outline
                text: root.title
            }
        }
        Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            role: "caption"
            color: Theme.outline
            text: "read-only · copy the option, change it, switch"
        }
    }

    Repeater {
        model: root.rows

        Rectangle {
            id: cf
            required property var modelData
            width: root.width
            height: Look.control.md
            radius: Look.radiusSmall
            color: modelData.hit ? Theme.primaryContainer : "transparent"
            border.width: modelData.hit ? 2 : 1
            border.color: modelData.hit ? Theme.primary : Theme.outlineVariant

            Icon {
                id: lock
                x: Look.space.md
                anchors.verticalCenter: parent.verticalCenter
                name: "lock"
                size: Look.icon.sm
                color: Theme.outline
            }
            Label {
                id: label
                anchors.left: lock.right
                anchors.leftMargin: Look.space.sm
                anchors.verticalCenter: parent.verticalCenter
                width: 7 * Look.space.lg
                role: "body"
                elide: Text.ElideRight
                color: Theme.onSurfaceVariant
                text: cf.modelData.label
            }
            Label {
                anchors.left: label.right
                anchors.leftMargin: Look.space.sm
                anchors.right: code.left
                anchors.rightMargin: Look.space.sm
                anchors.verticalCenter: parent.verticalCenter
                role: "body"
                elide: Text.ElideRight
                color: cf.modelData.set ? Theme.onSurface : Theme.onSurfaceVariant
                text: cf.modelData.value
            }
            Rectangle {
                id: code
                anchors.right: copy.left
                anchors.rightMargin: Look.space.xs
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(name.implicitWidth + 2 * Look.space.sm, cf.width * 0.5)
                height: Look.control.sm - Look.space.xs
                radius: Look.radiusSmall
                color: Theme.surfaceContainerLowest

                Label {
                    id: name
                    anchors.fill: parent
                    anchors.leftMargin: Look.space.sm
                    anchors.rightMargin: Look.space.sm
                    verticalAlignment: Text.AlignVCenter
                    role: "caption"
                    font.family: "monospace"
                    elide: Text.ElideLeft
                    color: Theme.onSurfaceVariant
                    text: cf.modelData.name
                }
            }
            IconButton {
                id: copy
                anchors.right: parent.right
                anchors.rightMargin: Look.space.xs
                anchors.verticalCenter: parent.verticalCenter
                kind: "plain"
                size: "sm"
                icon: "content_copy"
                accessibleName: "Copy " + cf.modelData.name
                onClicked: Welcome.copy(cf.modelData.name)
            }
        }
    }
}
