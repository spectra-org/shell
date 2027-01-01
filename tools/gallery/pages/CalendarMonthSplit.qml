import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// The month, split (default): the compact month with dots, the selected day's list under it at S and M; beside it at L.
// Now is FakeCalendar.calendarNow; today selected.
Page {
    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "S · month = \"split\""
                }
                CalendarWidgetContent {
                    layout: "s"
                    view: "month"
                    month: "split"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "M · month = \"split\", Sat 21 picked"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    month: "split"
                    selected: "2026-11-21"
                }
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "L · month = \"split\""
            }
            CalendarWidgetContent {
                layout: "l"
                view: "month"
                month: "split"
            }
        }
    }
}
