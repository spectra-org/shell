pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../../../modules/notifications/cards.js" as Cards
import "../blocks"

// A notification's actions as buttons, shared by the history looks.
// "Open" comes first (Cards.actions): the default action, or the app's
// window when Spectra knows its desktop entry (activates, removes).
//   notification: the notification object
//   look: "chips" (small pills, Open filled with its glyph, the rest tonal
//         on the card) | "tiles" (Caelestia's: equal-width tiles in one
//         row, a × tile first and a copy tile last) | "buttons" (pills, the
//         first filled, wrapping)
//   actionClicked(key), closeClicked(), copyClicked()
Item {
    id: root

    required property var notification
    property string look: "chips"

    signal actionClicked(string key)
    signal closeClicked
    signal copyClicked

    readonly property var _actions: Cards.actions(notification, Notifications.canOpen(notification))
    readonly property bool _tiles: look === "tiles"

    visible: _tiles || _actions.length > 0
    implicitHeight: _tiles ? tiles.implicitHeight : flow.implicitHeight

    Flow {
        id: flow
        width: parent.width
        visible: !root._tiles
        spacing: root.look === "chips" ? Look.space.sm : Look.space.sm

        Repeater {
            model: root._tiles ? [] : root._actions

            Button {
                required property var modelData
                required property int index
                size: "sm"
                kind: index === 0 ? "filled" : "tonal"
                icon: root.look === "chips" && modelData.key === "default" ? "open_in_new" : ""
                fill: index === 0 ? Theme.primary : root.look === "chips" ? Look.surfaceColor("highest") : Theme.secondaryContainer
                contentColor: index === 0 ? Theme.onPrimary : root.look === "chips" ? Theme.onSurface : Theme.onSecondaryContainer
                text: modelData.label
                activeFocusOnTab: false
                onClicked: root.actionClicked(modelData.key)
            }
        }
    }

    RowLayout {
        id: tiles
        width: parent.width
        visible: root._tiles
        spacing: Look.space.xs

        Tile {
            Layout.preferredWidth: Look.control.sm
            icon: "close"
            accessibleName: "Delete"
            onClicked: root.closeClicked()
        }
        Repeater {
            model: root._tiles ? root._actions : []

            Tile {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: implicitWidth
                text: modelData.label
                onClicked: root.actionClicked(modelData.key)
            }
        }
        Item {
            Layout.fillWidth: root._actions.length === 0
        }
        Tile {
            Layout.preferredWidth: Look.control.sm
            icon: "content_copy"
            accessibleName: "Copy"
            onClicked: root.copyClicked()
        }
    }

    // A tile: radiusSmall, surfaceContainerHighest, quiet text.
    component Tile: ButtonBase {
        id: tile

        property string text: ""
        property string icon: ""
        property string accessibleName: text

        implicitHeight: Look.control.sm
        implicitWidth: Math.max(Look.control.sm, label.implicitWidth + 2 * Look.space.sm)
        radius: Look.radiusSmall
        fill: Look.surfaceColor("highest")
        contentColor: Theme.onSurfaceVariant
        activeFocusOnTab: false
        Accessible.name: accessibleName

        Label {
            id: label
            anchors.centerIn: parent
            width: Math.min(implicitWidth, tile.width - 2 * Look.space.sm)
            visible: tile.text !== ""
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            elide: Text.ElideRight
            text: tile.text
        }
        Icon {
            anchors.centerIn: parent
            visible: tile.icon !== ""
            name: tile.icon
            size: Look.icon.md
            color: Theme.onSurfaceVariant
        }
    }
}
