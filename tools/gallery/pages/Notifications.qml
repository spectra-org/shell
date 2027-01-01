import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/notifications"
import "../shell/designs/minimal/blocks"

// Single cards: popup, critical, history style (meta, selected).
Page {
    Row {
        spacing: Look.space.xl
        Column {
            spacing: Look.spacing
            NotificationCard {
                width: Look.notifWidth
                notification: FakeNotifications.notifications[0]
            }
            NotificationCard {
                width: Look.notifWidth
                notification: FakeNotifications.notifications[1]
            }
        }
        Column {
            spacing: Look.spacing
            NotificationCard {
                width: Look.notifWidth
                notification: FakeNotifications.notifications[3]
                closable: false
                showMeta: true
                floating: false
                bodyLines: 3
                selected: true
            }
            NotificationCard {
                width: Look.notifWidth
                notification: FakeNotifications.notifications[2]
                closable: false
                showMeta: true
                floating: false
                bodyLines: 3
            }
        }
    }
}
