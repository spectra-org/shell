import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// The calendar widget's looks: bold and balanced at L (quiet is
// CalendarSizes), M bold and balanced, while sharing busy and hidden.
Page {
    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "D2 · bold (L)"
                }
                CalendarWidgetContent {
                    layout: "l"
                    view: "month"
                    look: "bold"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "P2 · hidden while sharing (M)"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    privacy: "hidden"
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "D3 · balanced (L)"
                }
                CalendarWidgetContent {
                    layout: "l"
                    view: "month"
                    look: "balanced"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "D2 · bold (M)"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    look: "bold"
                }
            }
        }
    }
}
