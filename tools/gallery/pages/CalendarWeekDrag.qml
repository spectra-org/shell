import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"
import "../shell/modules/calendar/calendar.js" as C

// A drag on the week: the new event Thu 14:00-15:30 as a ghost
// and its title popover, at M and L; a docked week.
Page {
    id: page

    readonly property var draft: C.newDraft("2026-11-19", 14 * 60, 15 * 60 + 30, Calendar.target)

    FakePlayer {
        id: spotify
    }

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "ED3 · M week, Thu 14:00-15:30"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "week"
                    dragState: ({
                            draft: page.draft
                        })
                    newAnchor: Qt.rect(260, 256, 62, 68)
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "ED3 · L week, typed"
                }
                CalendarWidgetContent {
                    layout: "l"
                    view: "week"
                    dragState: ({
                            draft: page.draft
                        })
                    newAnchor: Qt.rect(442, 207, 122, 68)
                    quickText: "Call the plumber"
                }
            }
        }
    }
}
