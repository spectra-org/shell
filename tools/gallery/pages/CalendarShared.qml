import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"

// Shared calendars: Family is Anna's, shared with you (group); Work
// is yours, shared with 3 (share). Each placement (`shared_mark`) in turn:
// "end" (default: at the row's end, the corner of week blocks, the end
// of bars, chips, sheet rows and legend chips, the popover line with who)
// and "marker" (the glyph in place of the colour dot, bar or swatch, in
// the calendar colour; blocks, bars and bold rows: before the title). Last
// row: busy and "off", no marks.
Page {
    readonly property var dinner: Calendar.eventsOn("2026-11-20").find(e => e.title === "Dinner at Mum's") ?? null
    readonly property var review: Calendar.eventsOn("2026-11-20").find(e => e.title === "Design review") ?? null
    readonly property rect topRow: Qt.rect(16, 120, 508, 32)

    Column {
        spacing: Look.space.xxl

        Variant {
            mark: "end"
            title: "SM3 · end (default)"
        }
        Variant {
            mark: "marker"
            title: "SM2 · marker"
        }

        Row {
            spacing: Look.space.xl
            Cell {
                label: "P1 · busy: no marks"
                CalendarWidgetContent {
                    toggles: "chips"
                    layout: "s"
                    view: "agenda"
                    privacy: "busy"
                }
            }
            Cell {
                label: "off · no marks"
                CalendarWidgetContent {
                    toggles: "chips"
                    layout: "s"
                    view: "agenda"
                    shareMark: "off"
                }
            }
            Cell {
                label: "off · the sheet"
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    sheetOpen: true
                    shareMark: "off"
                }
            }
        }
    }

    component Variant: Column {
        id: variant
        property string mark: "end"
        property string title: ""
        spacing: Look.space.xl

        Label {
            role: "title"
            text: variant.title
        }
        Row {
            spacing: Look.space.xl
            Cell {
                label: "CT5 · the sheet"
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    sheetOpen: true
                    shareMark: variant.mark
                }
            }
            Cell {
                label: "CT1 · legend, agenda rows"
                CalendarWidgetContent {
                    toggles: "chips"
                    layout: "s"
                    view: "agenda"
                    shareMark: variant.mark
                }
            }
            Cell {
                label: "Popover · Family · shared by Anna"
                CalendarWidgetContent {
                    layout: "s"
                    view: "agenda"
                    popEvent: dinner
                    popAnchor: topRow
                    shareMark: variant.mark
                }
            }
            Cell {
                label: "Popover · Work · shared with 3"
                CalendarWidgetContent {
                    layout: "s"
                    view: "agenda"
                    popEvent: review
                    popAnchor: topRow
                    shareMark: variant.mark
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Cell {
                label: "L week: all-day chips, blocks (80 px and wider)"
                CalendarWidgetContent {
                    layout: "l"
                    view: "week"
                    toggles: "chips"
                    shareMark: variant.mark
                }
            }
            Cell {
                label: "MO1 · L month bars, day list"
                CalendarWidgetContent {
                    layout: "l"
                    view: "month"
                    month: "bars"
                    shareMark: variant.mark
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Cell {
                label: "MO3 · M day list, quiet"
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    shareMark: variant.mark
                }
            }
            Cell {
                label: "MO3 · M day list, bold"
                CalendarWidgetContent {
                    layout: "m"
                    view: "month"
                    look: "bold"
                    shareMark: variant.mark
                }
            }
            Cell {
                label: "M week (narrow blocks)"
                CalendarWidgetContent {
                    layout: "m"
                    view: "week"
                    shareMark: variant.mark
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
