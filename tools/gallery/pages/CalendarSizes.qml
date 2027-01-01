import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// The calendar widget in its sizes with the default view (no view set):
// Agenda at every size. Month: CalendarViews, CalendarMonthSplit.
// Now is FakeCalendar.calendarNow.
Page {
    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "S · default (agenda)"
                }
                CalendarWidgetContent {
                    layout: "s"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "M · default (agenda)"
                }
                CalendarWidgetContent {
                    layout: "m"
                }
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "L · default (agenda)"
            }
            CalendarWidgetContent {
                layout: "l"
            }
        }
    }
}
