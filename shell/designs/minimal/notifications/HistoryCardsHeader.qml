import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// The header of the cards and stacks looks: "Notifications"
// with the count in a primary pill, do not disturb and Clear all (shown
// with entries). Cards: DND a bell icon button, on a labelled filled pill;
// Clear all an icon. Stacks: the bell turns yellow when on (the banner
// under the header says it); Clear all a labelled button.
//   count, serving, dnd
//   look: "cards" | "stacks"
RowLayout {
    id: root

    property int count: 0
    property bool serving: true
    property bool dnd: false
    property string look: "cards"

    readonly property bool _stacks: look === "stacks"

    spacing: Look.space.sm

    Label {
        Layout.leftMargin: Look.space.xs
        role: "headline"
        color: root.serving ? Theme.onSurface : Theme.onSurfaceVariant
        text: "Notifications"
    }
    Rectangle {
        visible: root.count > 0
        implicitWidth: Math.max(height, countLabel.implicitWidth + 2 * Look.space.sm)
        implicitHeight: HistorySizes.countHeight
        radius: Look.radiusFull
        color: Theme.primary

        Label {
            id: countLabel
            anchors.centerIn: parent
            role: "caption"
            tabular: true
            color: Theme.onPrimary
            text: root.count
        }
    }
    Item {
        Layout.fillWidth: true
    }
    IconButton {
        visible: !root.dnd || root._stacks
        size: "sm"
        kind: "tonal"
        fill: root.dnd ? Theme.yellow : Look.surfaceColor("high")
        contentColor: root.dnd ? Theme.onPrimary : Theme.onSurface
        iconFilled: root.dnd
        icon: "notifications_paused"
        iconSize: Look.icon.md
        accessibleName: "Do not disturb"
        activeFocusOnTab: false
        onClicked: Notifications.toggleDnd()
    }
    Button {
        visible: root.dnd && !root._stacks
        size: "sm"
        kind: "filled"
        icon: "notifications_paused"
        text: "Do not disturb"
        activeFocusOnTab: false
        onClicked: Notifications.toggleDnd()
    }
    Button {
        visible: root.count > 0 && root._stacks
        size: "sm"
        kind: "tonal"
        fill: Look.surfaceColor("high")
        contentColor: Theme.onSurface
        text: "Clear all"
        activeFocusOnTab: false
        onClicked: Notifications.clear()
    }
    IconButton {
        visible: root.count > 0 && !root._stacks
        size: "sm"
        kind: "tonal"
        fill: Look.surfaceColor("high")
        contentColor: Theme.onSurface
        icon: "clear_all"
        iconSize: Look.icon.md
        accessibleName: "Clear all"
        activeFocusOnTab: false
        onClicked: Notifications.clear()
    }
}
