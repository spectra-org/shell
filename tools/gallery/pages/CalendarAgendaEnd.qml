import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// The widget's agenda (WA2) at M and S: as it opens (the list fades into
// the card with a thumb while there is more) and scrolled to its end
// ("Nothing after <day>").
Page {
    Row {
        spacing: Look.space.xl

        Repeater {
            model: [
                {
                    layout: "m",
                    end: false,
                    label: "WA2 · M, more below"
                },
                {
                    layout: "m",
                    end: true,
                    label: "WA2 · M, the end"
                },
                {
                    layout: "s",
                    end: true,
                    label: "WA2 · S, the end"
                }
            ]

            Column {
                required property var modelData
                spacing: Look.space.sm

                Label {
                    role: "label"
                    text: parent.modelData.label
                }
                CalendarWidgetContent {
                    layout: parent.modelData.layout
                    view: "agenda"
                    agendaEnd: parent.modelData.end
                }
            }
        }
    }
}
