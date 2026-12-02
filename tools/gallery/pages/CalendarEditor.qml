import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"
import "../shell/modules/calendar/calendar.js" as C

// The editor sheet over the card: a new event (repeat
// presets), editing Dentist (Delete, Nextcloud), the conflict banner, the
// date picker and the repeat menu; S and M.
Page {
    id: page

    readonly property var dentist: Calendar.eventsOn("2026-11-20").find(e => e.title === "Dentist") ?? null
    readonly property var fresh: {
        const d = C.newDraft("2026-11-21", 13 * 60, 14 * 60, Calendar.target);
        d.title = "Lunch with Anna";
        d.location = "Café Central";
        d.calendar = "family";
        return d;
    }

    Timer {
        interval: 300
        running: true
        onTriggered: {
            dateCard.openDate("2026-11-20", dateAnchor, null);
            repeatCard.openMenu(["Does not repeat", "Every day", "Weekly on Saturday", "Monthly on day 21", "Yearly on 21 November"].map((t, i) => ({
                        key: "k" + i,
                        text: t,
                        checked: i === 2
                    })), repeatAnchor, null);
        }
    }

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "ED4 · new event (M)"
                }
                CalendarWidgetContent {
                    layout: "m"
                    view: "agenda"
                    editorState: ({
                            draft: page.fresh,
                            ev: null
                        })
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "ED4 · edit Dentist (S)"
                }
                CalendarWidgetContent {
                    layout: "s"
                    view: "agenda"
                    editorState: ({
                            draft: C.draftOf(page.dentist),
                            ev: page.dentist
                        })
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "ED4 · conflict (S)"
                }
                CalendarWidgetContent {
                    layout: "s"
                    view: "agenda"
                    editorState: ({
                            draft: C.draftOf(page.dentist),
                            ev: page.dentist,
                            status: "conflict"
                        })
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "ED4 · the date picker (M)"
                }
                CalendarWidgetContent {
                    id: dateCard
                    layout: "m"
                    view: "agenda"
                    editorState: ({
                            draft: C.draftOf(page.dentist),
                            ev: page.dentist
                        })

                    Item {
                        id: dateAnchor
                        x: 16
                        y: 196
                        width: 300
                        height: 48
                    }
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "ED4 · the repeat menu (M)"
                }
                CalendarWidgetContent {
                    id: repeatCard
                    layout: "m"
                    view: "agenda"
                    editorState: ({
                            draft: page.fresh,
                            ev: null
                        })

                    Item {
                        id: repeatAnchor
                        x: 16
                        y: 420
                        width: 300
                        height: 48
                    }
                }
            }
        }
    }
}
