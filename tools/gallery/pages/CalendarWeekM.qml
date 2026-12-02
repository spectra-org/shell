import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// Week at every size: M (seven narrow columns, a time axis,
// blocks with the colour and a short title, from an hour before now) and S
// (columns too narrow for titles: the colour only).
Page {
    Row {
        spacing: Look.space.xl
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "M · week"
            }
            CalendarWidgetContent {
                layout: "m"
                view: "week"
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "S · week"
            }
            CalendarWidgetContent {
                layout: "s"
                view: "week"
            }
        }
    }
}
