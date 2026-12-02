pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../modules/lock"
import "../../modules/notifications"
import "blocks"

// Notifications that came in while locked. Never their text or
// sender: "glance" is one number, "full" adds a count per app (its name).
// Shown only while there is something (LockView hides it at zero).
//   privacy: "full" | "glance"
//   items: the notification history, newest first (default: the daemon's)
//   since: unix seconds; older ones don't count (default: the lock's start)
LockCard {
    id: card

    property string privacy: "glance"
    property var items: Notifications.history
    property real since: Lock.lockedAt > 0 ? Lock.lockedAt / 1000 : 0
    readonly property var fresh: (items ?? []).filter(n => (n.time ?? 0) >= since)
    readonly property int count: fresh.length
    // [{app, n}] by count, at most three.
    readonly property var apps: {
        const by = {};
        for (const n of fresh) {
            const a = n.app || "Unknown app";
            by[a] = (by[a] ?? 0) + 1;
        }
        return Object.keys(by).map(a => ({
                    app: a,
                    n: by[a]
                })).sort((x, y) => y.n - x.n || x.app.localeCompare(y.app)).slice(0, 3);
    }

    icon: "notifications"
    label: "Notifications"

    // The history is only sent on request: ask now and on every change.
    Component.onCompleted: Notifications.requestHistory()
    Connections {
        target: Notifications
        function onHistoryRevChanged() {
            Notifications.requestHistory();
        }
    }

    Label {
        role: "title"
        tabular: true
        text: card.count + " new"
    }

    Repeater {
        model: card.privacy === "full" ? card.apps : []

        RowLayout {
            id: row
            required property var modelData
            Layout.fillWidth: true
            spacing: Look.space.sm

            Label {
                Layout.fillWidth: true
                role: "body"
                elide: Text.ElideRight
                text: row.modelData.app
            }
            Label {
                role: "bodyStrong"
                tabular: true
                color: Theme.onSurfaceVariant
                text: row.modelData.n
            }
        }
    }
}
