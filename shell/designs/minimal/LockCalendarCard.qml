pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../modules/calendar"
import "calendar"
import "blocks"

// Today on the lock, under the calendar's own lock rules (hidden while
// sharing, `[calendar.lock] empty`). "full": the next two
// events, time, colour and title; "glance": how many are left and when the
// next one starts, no titles.
//   privacy: "full" | "glance"
//   pending: today's events not over yet (default: Calendar.todayLeft)
LockCard {
    id: card

    property string privacy: "full"
    property var pending: Calendar.todayLeft
    readonly property var next: pending[0] ?? null

    icon: "event"
    label: "Today"

    Label {
        Layout.fillWidth: true
        visible: card.next === null
        role: "body"
        color: Theme.onSurfaceVariant
        text: "Nothing more today"
    }

    // Glance: "3 left today · next 14:00".
    Label {
        Layout.fillWidth: true
        visible: card.next !== null && card.privacy !== "full"
        role: "title"
        tabular: true
        text: card.next === null ? "" : card.pending.length + (card.pending.length === 1 ? " event" : " events") + " left · next " + (card.next.t0 <= Calendar.nowMs ? "now" : CalendarFormat.minute(card.next.sm))
    }

    Repeater {
        model: card.privacy === "full" ? card.pending.slice(0, 2) : []

        RowLayout {
            id: row
            required property var modelData
            Layout.fillWidth: true
            spacing: Look.space.sm

            Rectangle {
                Layout.preferredWidth: Look.space.xs
                Layout.preferredHeight: Look.icon.lg
                radius: width / 2
                color: CalendarFormat.colorOf(row.modelData.color ?? "")
            }
            Label {
                role: "bodyStrong"
                tabular: true
                text: row.modelData.t0 <= Calendar.nowMs ? "now" : CalendarFormat.minute(row.modelData.sm)
            }
            Label {
                Layout.fillWidth: true
                role: "body"
                elide: Text.ElideRight
                text: row.modelData.title || "(no title)"
            }
            Label {
                readonly property string rel: CalendarFormat.relative(row.modelData)
                visible: rel !== "" && rel !== "now"
                role: "caption"
                tabular: true
                color: Theme.onSurfaceVariant
                text: rel
            }
        }
    }

    Label {
        visible: card.privacy === "full" && card.pending.length > 2
        role: "caption"
        color: Theme.onSurfaceVariant
        text: "+" + (card.pending.length - 2) + " more today"
    }
}
