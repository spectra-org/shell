pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// One app's stack in the stacks look. One card family closed and fanned
// out: the top card is always the app's newest entry with the app's header;
// closed, the rest sits behind it as one or two slivers and "+N"; a click
// fans it out: the slivers grow into the same cards under it (smooth
// height), the top card's header turns "+N" into Clear and a fold chevron.
// A click on a card (or a single-entry stack) opens it.
//   group:    a cards.js group {key, app, site, n, count, items}
//   fanned:   the stack is fanned out
//   openedId: the opened entry (-1 = none)
//   now:      wall clock in ms
//   fanToggled(), cleared(), opened(id)
Item {
    id: root

    required property var group
    property bool fanned: false
    property int openedId: -1
    property real now: Date.now()

    signal fanToggled
    signal cleared
    signal opened(int id)

    readonly property bool _fan: fanned && group.count > 1
    readonly property var _rest: group.items.slice(1)

    implicitHeight: col.implicitHeight

    function _act(n, key) {
        Notifications.invoke(n.id, key);
        Notifications.close();
    }

    ColumnLayout {
        id: col
        width: parent.width
        spacing: 0

        HistoryStackCard {
            Layout.fillWidth: true
            notification: root.group.n
            site: root.group.site
            more: root.group.count - 1
            fanned: root._fan
            opened: root.openedId === root.group.n.id
            now: root.now
            onClicked: root.group.count > 1 && !root._fan ? root.fanToggled() : root.opened(root.group.n.id)
            onDismissed: Notifications.remove(root.group.n.id)
            onActionClicked: key => root._act(root.group.n, key)
            onFoldClicked: root.fanToggled()
            onClearClicked: root.cleared()
        }

        // Closed: the slivers of the cards behind (they fold away as the
        // cards come out).
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root._fan ? 0 : slivers.implicitHeight
            visible: root.group.count > 1
            opacity: root._fan ? 0 : 1
            clip: true
            Behavior on Layout.preferredHeight {
                LargeAnim {}
            }
            Behavior on opacity {
                SmallAnim {}
            }

            Column {
                id: slivers
                width: parent.width

                Sliver {
                    inset: HistorySizes.sliverInset
                    height: HistorySizes.sliver
                    opacity: 0.6
                }
                Sliver {
                    visible: root.group.count > 2
                    inset: HistorySizes.sliverInsetBack
                    height: HistorySizes.sliverBack
                    opacity: 0.4
                }
            }
        }

        // Fanned out: the same cards under the top one.
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root._fan ? rest.implicitHeight : 0
            clip: true
            Behavior on Layout.preferredHeight {
                LargeAnim {}
            }

            ColumnLayout {
                id: rest
                width: parent.width
                spacing: Look.space.sm

                Item {
                    implicitHeight: 0
                }
                Repeater {
                    model: root._fan || rest.parent.height > 0 ? root._rest : []

                    HistoryStackCard {
                        required property var modelData
                        Layout.fillWidth: true
                        notification: modelData
                        header: false
                        opened: root.openedId === modelData.id
                        now: root.now
                        onClicked: root.opened(modelData.id)
                        onDismissed: Notifications.remove(modelData.id)
                        onActionClicked: key => root._act(modelData, key)
                    }
                }
            }
        }
    }

    // A card behind the top one: its lower edge peeking out.
    component Sliver: Item {
        property real inset: 0

        width: parent.width

        Rectangle {
            x: parent.inset
            width: parent.width - 2 * parent.inset
            height: parent.height
            bottomLeftRadius: Look.radiusNormal
            bottomRightRadius: Look.radiusNormal
            color: Look.surfaceColor("high")
        }
    }
}
