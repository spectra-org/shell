pragma ComponentBehavior: Bound

import QtQuick
import ".."
import "../../../modules/notifications"

// Notification popups, the cards: newest first, at most five.
// Set `width`; the height follows the cards. PopupStack is the window
// around it.
//   popups: protocol `popups` entries (default: live)
//   active: the stack is shown (the relative times tick only then)
//   replyPlace: where a reply field opens here ("popup:<screen>")
Item {
    id: stack

    property var popups: Notifications.popups
    property bool active: false
    property string replyPlace: "popup"
    // A reply field is open in one of these cards.
    readonly property bool replying: Notifications.replyId !== -1 && Notifications.replyPlace === replyPlace

    // Wall clock for the relative times; ticks only while shown.
    property real now: Date.now()

    onActiveChanged: {
        if (active)
            now = Date.now();
    }

    implicitHeight: col.implicitHeight

    Timer {
        interval: 30000
        repeat: true
        running: stack.active
        onTriggered: stack.now = Date.now()
    }

    Column {
        id: col
        width: parent.width
        spacing: Look.space.sm

        Repeater {
            model: stack.popups.slice(0, 5)

            NotificationCard {
                id: card
                required property var modelData

                width: col.width
                notification: modelData
                now: stack.now
                bodyLines: 5
                replyPlace: stack.replyPlace
                // The app's default action, its window focused, gone.
                onClicked: Notifications.activate(card.modelData.id)
                onCloseClicked: Notifications.dismiss(card.modelData.id)
                onActionClicked: key => Notifications.invoke(card.modelData.id, key)
            }
        }
    }
}
