import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/notifications"
import "../shell/designs/minimal/blocks"

// The popup stack: a normal and a critical card.
Page {
    PopupStackContent {
        width: Look.notifWidth - 2 * Look.spacing
        popups: FakeNotifications.notifications.slice(0, 3)
    }
}
