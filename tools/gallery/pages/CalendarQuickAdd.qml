import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"

// Quick add: the line under the header with what was read as
// chips (day, time, place, calendar), at M agenda, S agenda and L month;
// the calendar chip's menu; empty.
Page {
    id: page

    readonly property var lunch: ({
            title: "Lunch with Anna",
            start: "2026-11-21T13:00:00+01:00",
            end: "2026-11-21T14:00:00+01:00",
            all_day: false,
            location: "Café Central",
            account: "cloud",
            calendar: "family"
        })

    Timer {
        interval: 300
        running: true
        onTriggered: menuCard.openMenu(Calendar.writable.map(c => ({
                    key: c.account + "/" + c.id,
                    text: c.name,
                    color: c.color,
                    checked: c.id === "family"
                })), menuAnchor, null)
    }

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "ED1 · M agenda, typed and read"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "agenda"
                    quickOpen: true
                    quickText: "Lunch with Anna tomorrow 13:00 @Café Central #family"
                    quickParsed: page.lunch
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "ED1 · S agenda, the calendar menu"
                }
                CalendarWidgetContent {
                    id: menuCard
                    layout: "s"
                    view: "agenda"
                    quickOpen: true
                    quickText: "Lunch with Anna tomorrow 13:00 @Café Central #family"
                    quickParsed: page.lunch

                    Item {
                        id: menuAnchor
                        x: 16
                        y: 136
                        width: 120
                        height: 32
                    }
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "ED1 · S, empty"
                }
                CalendarWidgetContent {
                    layout: "s"
                    view: "agenda"
                    quickOpen: true
                }
            }
        }
        Column {
            spacing: Look.space.sm
            Label {
                role: "label"
                text: "ED1 · L month"
            }
            CalendarWidgetContent {
                layout: "l"
                view: "month"
                quickOpen: true
                quickText: "Lunch with Anna tomorrow 13:00 @Café Central #family"
                quickParsed: page.lunch
            }
        }
    }
}
