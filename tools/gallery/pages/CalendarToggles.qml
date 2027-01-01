import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"

// The legend: Work hidden (hollow, dim chip; its events gone
// from the views and the counts), the sync line on hover, busy (dots
// only, no names) and many calendars (the row scrolls).
Page {
    id: page

    function refresh(): void {
        const l = Daemon.state?.look ?? {
            style: "filled",
            font: "rubik"
        };
        Daemon.state = Fake.state(l.style, l.font);
        CalendarLink.info = FakeCalendar.calendarInfo;
        CalendarLink.reply = {
            from: "2026-10-26",
            to: "2026-12-07",
            hidden: false,
            events: FakeCalendar.calendarEvents
        };
    }

    Component.onCompleted: {
        FakeCalendar.calendarHidden = ["work"];
        refresh();
    }
    Component.onDestruction: {
        FakeCalendar.calendarHidden = [];
        refresh();
    }

    readonly property var many: [
        {
            account: "cloud",
            id: "personal",
            name: "Personal",
            color: "#a6da95",
            shown: true
        },
        {
            account: "cloud",
            id: "work",
            name: "Work",
            color: "peach",
            shown: false
        },
        {
            account: "cloud",
            id: "family",
            name: "Family",
            color: "mauve",
            shown: true
        },
        {
            account: "holidays",
            id: "holidays",
            name: "Holidays",
            color: "sky",
            shown: true
        },
        {
            account: "cloud",
            id: "gym",
            name: "Gym",
            color: "teal",
            shown: true
        },
        {
            account: "cloud",
            id: "school",
            name: "School",
            color: "pink",
            shown: true
        },
        {
            account: "cloud",
            id: "band",
            name: "Band rehearsals",
            color: "red",
            shown: false
        }
    ]

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "CT1 · S agenda, Work hidden"
                }
                CalendarWidgetContent {
                    toggles: "chips"
                    layout: "s"
                    view: "agenda"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "CT1 · M month, Work hidden"
                }
                CalendarWidgetContent {
                    toggles: "chips"
                    layout: "m"
                    view: "month"
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "P1 · busy: dots, no names"
                }
                CalendarWidgetContent {
                    toggles: "chips"
                    layout: "s"
                    view: "agenda"
                    privacy: "busy"
                }
            }
        }
        Row {
            spacing: Look.space.xl
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Footer: many calendars (scrolls)"
                }
                Surface {
                    width: CalendarLook.width.s
                    height: CalendarLook.chip + 2 * Look.padding
                    radius: Look.radiusLarge
                    CalendarLegend {
                        x: Look.padding
                        y: Look.padding
                        width: parent.width - 2 * Look.padding
                        legend: page.many
                    }
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Footer: hovering the cloud"
                }
                Surface {
                    width: CalendarLook.width.s
                    height: CalendarLook.chip + 2 * Look.padding
                    radius: Look.radiusLarge
                    CalendarLegend {
                        x: Look.padding
                        y: Look.padding
                        width: parent.width - 2 * Look.padding
                        forceLine: true
                    }
                }
            }
            Column {
                spacing: Look.space.sm
                Label {
                    role: "label"
                    text: "Footer: no calendars yet"
                }
                Surface {
                    width: CalendarLook.width.s
                    height: CalendarLook.chip + 2 * Look.padding
                    radius: Look.radiusLarge
                    CalendarLegend {
                        x: Look.padding
                        y: Look.padding
                        width: parent.width - 2 * Look.padding
                        legend: []
                        status: ({
                                kind: "never"
                            })
                    }
                }
            }
        }
    }
}
