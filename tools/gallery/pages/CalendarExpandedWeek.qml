import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// The expanded card with Week: CalendarLook.hour per hour, scrolled to an
// hour before now; and the same while sharing (busy).
Page {
    Column {
        spacing: Look.space.xl

        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "Expanded · week"
            }
            CalendarWidgetContent {
                layout: "l"
                expanded: true
                view: "week"
                wantWidth: CalendarLook.expanded.w
                wantHeight: CalendarLook.expanded.h
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "P1 · busy (expanded week)"
            }
            CalendarWidgetContent {
                layout: "l"
                expanded: true
                view: "week"
                privacy: "busy"
                wantWidth: CalendarLook.expanded.w
                wantHeight: CalendarLook.expanded.h
            }
        }
    }
}
