import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"

// Editing in the popover, M agenda: the popover with edit and
// delete, the form in place, saving, not saved (Retry), the conflict
// banner, a repeating event (Repeats · edit in Nextcloud, Delete series and
// its confirm), a read-only calendar, the undo snackbar and a failed delete.
Page {
    readonly property var dentist: Calendar.eventsOn("2026-11-20").find(e => e.title === "Dentist") ?? null
    readonly property var climbing: Calendar.eventsOn("2026-11-24").find(e => e.title === "Climbing") ?? null
    readonly property var holiday: Calendar.eventsOn("2026-11-15").find(e => e.title === "St. Leopold") ?? null
    readonly property rect dentistRow: Qt.rect(16, 196, 508, 32)
    readonly property rect topRow: Qt.rect(16, 120, 508, 32)
    readonly property var undoAt: Date.now() + 4000

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Cell {
                label: "ED2 · popover with edit and delete"
                CalendarWidgetContent {
                    layout: "m"
                    view: "agenda"
                    popEvent: dentist
                    popAnchor: dentistRow
                }
            }
            Cell {
                label: "ED2 · edit: the form in place"
                CalendarWidgetContent {
                    layout: "m"
                    view: "agenda"
                    popEvent: dentist
                    popAnchor: topRow
                    popMode: "edit"
                }
            }
            Cell {
                label: "ED2 · saving"
                CalendarWidgetContent {
                    layout: "m"
                    view: "agenda"
                    popEvent: dentist
                    popAnchor: topRow
                    popMode: "edit"
                    popStatus: "saving"
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Cell {
                label: "ED2 · not saved (Retry)"
                CalendarWidgetContent {
                    layout: "m"
                    view: "agenda"
                    popEvent: dentist
                    popAnchor: topRow
                    popMode: "edit"
                    popStatus: "error"
                }
            }
            Cell {
                label: "ED2 · conflict"
                CalendarWidgetContent {
                    layout: "m"
                    view: "agenda"
                    popEvent: dentist
                    popAnchor: Qt.rect(16, 60, 508, 0)
                    popMode: "edit"
                    popStatus: "conflict"
                }
            }
            Cell {
                label: "Undo snackbar (Dentist deleted)"
                CalendarWidgetContent {
                    layout: "m"
                    view: "agenda"
                    undoItem: ({
                            req: 1,
                            title: "Dentist",
                            until: undoAt,
                            error: ""
                        })
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Cell {
                label: "Repeating (Climbing): edit in Nextcloud"
                CalendarWidgetContent {
                    layout: "s"
                    view: "agenda"
                    shown: "2026-11-24"
                    popEvent: climbing
                    popAnchor: topRow
                }
            }
            Cell {
                label: "Repeating: Delete series, confirm"
                CalendarWidgetContent {
                    layout: "s"
                    view: "agenda"
                    shown: "2026-11-24"
                    popEvent: climbing
                    popAnchor: topRow
                    popMode: "series"
                }
            }
            Cell {
                label: "Read-only calendar (Holidays)"
                CalendarWidgetContent {
                    layout: "s"
                    view: "agenda"
                    popEvent: holiday
                    popAnchor: topRow
                }
            }
            Cell {
                label: "Delete failed"
                CalendarWidgetContent {
                    layout: "s"
                    view: "agenda"
                    undoItem: ({
                            req: 1,
                            title: "Dentist",
                            until: undoAt,
                            error: "offline"
                        })
                }
            }
        }
    }

    component Cell: Column {
        property string label: ""
        spacing: Look.space.sm
        Label {
            role: "label"
            text: parent.label
        }
    }
}
