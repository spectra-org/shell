import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// The calendar widget's other views: L week, M agenda, S month, S days (`view = "days"` only, not in
// the switch).
Page {
    Column {
        spacing: Look.space.xl

        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "L · week (CW3)"
            }
            CalendarWidgetContent {
                layout: "l"
                view: "week"
            }
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "M · agenda"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "agenda"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "S · month"
                }
                CalendarWidgetContent {
                    layout: "s"
                    view: "month"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "S · days (config only)"
                }
                CalendarWidgetContent {
                    layout: "s"
                    view: "days"
                }
            }
        }
    }
}
