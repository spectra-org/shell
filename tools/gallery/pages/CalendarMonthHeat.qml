import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// The month, heat: days tinted by how busy they are; at L the day list beside it.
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
                    text: "S · month = \"heat\""
                }
                CalendarWidgetContent {
                    layout: "s"
                    view: "month"
                    month: "heat"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "M · month = \"heat\""
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    month: "heat"
                }
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "L · month = \"heat\""
            }
            CalendarWidgetContent {
                layout: "l"
                view: "month"
                month: "heat"
            }
        }
    }
}
