import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"

// The calendar widget's states: the event popover, busy blocks
// (month and agenda), the expanded card growing out of its top-left corner
// (half way, then done), balanced at M.
Page {
    readonly property var dentist: Calendar.eventsOn("2026-11-20").find(e => e.title === "Dentist") ?? null

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Popover (a click on Dentist)"
                }
                CalendarWidgetContent {
                    layout: "l"
                    view: "month"
                    popEvent: dentist
                    popAnchor: Qt.rect(352, 306, 376, 38)
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "D3 · balanced (M)"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    look: "balanced"
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "P1 · busy (L month)"
                }
                CalendarWidgetContent {
                    layout: "l"
                    view: "month"
                    privacy: "busy"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "P1 · busy (M agenda)"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "agenda"
                    privacy: "busy"
                }
            }
        }
    }
}
