import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// Week (WW2) at M and S: as many days as fit at ~110 px (M four from
// yesterday, S three from today), 08-22 fitting the height.
Page {
    Row {
        spacing: Look.space.xl
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "WW2 · M week (four days)"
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
                text: "WW2 · S week (three days)"
            }
            CalendarWidgetContent {
                layout: "s"
                view: "week"
            }
        }
    }
}
