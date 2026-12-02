import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// The calendar widget's L card with the agenda and the days views.
Page {
    Column {
        spacing: Look.space.xl

        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "L · agenda"
            }
            CalendarWidgetContent {
                layout: "l"
                view: "agenda"
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "L · days"
            }
            CalendarWidgetContent {
                layout: "l"
                view: "days"
            }
        }
    }
}
