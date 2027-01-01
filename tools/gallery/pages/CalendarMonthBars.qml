import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// The month, bars: title bars (at S the dots of split); at L the day list beside it.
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
                    text: "S · month = \"bars\""
                }
                CalendarWidgetContent {
                    layout: "s"
                    view: "month"
                    month: "bars"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "M · month = \"bars\""
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    month: "bars"
                }
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "L · month = \"bars\""
            }
            CalendarWidgetContent {
                layout: "l"
                view: "month"
                month: "bars"
            }
        }
    }
}
