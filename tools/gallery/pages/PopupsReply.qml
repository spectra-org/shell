import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/notifications"
import "../shell/modules/notifications"

// Inline reply in a popup (PN3): a phone message with its Reply button,
// and the same card after Reply with a draft typed (the field focused).
Page {
    Row {
        spacing: Look.space.xl

        PopupStackContent {
            width: Look.notifWidth - 2 * Look.spacing
            popups: [FakeNotifications.phoneMessage]
            replyPlace: "gallery:closed"
        }

        PopupStackContent {
            width: Look.notifWidth - 2 * Look.spacing
            popups: [FakeNotifications.phoneMessage]
            replyPlace: "gallery:open"
        }
    }

    // The user clicked Reply in the second stack and typed.
    Component.onCompleted: {
        Notifications.replyDraft = "Yes! Bring it";
        Notifications.replyPlace = "gallery:open";
        Notifications.replyId = FakeNotifications.phoneMessage.id;
    }
    Component.onDestruction: Notifications.endReply()
}
