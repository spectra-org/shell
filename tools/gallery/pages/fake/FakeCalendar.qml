pragma Singleton

import Quickshell
import QtQuick

// Fake calendars and events, and the clock they are seen at.
Singleton {
    // Calendar: Friday 20 November 2026, 13:40, as the mockups. Four
    // calendars in two accounts; personal's colour as #rrggbb (the others
    // palette role names). Shared: Family is Anna's, shared with you;
    // Work is yours, shared with 3.
    readonly property var calendarNow: new Date(2026, 10, 20, 13, 40)
    // Calendars hidden with the legend, set by a page: the daemon would
    // leave their events out and mark them `shown: false`.
    property var calendarHidden: []
    readonly property var calendarEvents: {
        // The local offset, so the times read as written in any time zone.
        const o = -calendarNow.getTimezoneOffset();
        const tz = (o < 0 ? "-" : "+") + String(Math.floor(Math.abs(o) / 60)).padStart(2, "0") + ":" + String(Math.abs(o) % 60).padStart(2, "0");
        const cal = {
            personal: ["cloud", "#a6da95"],
            work: ["cloud", "peach"],
            family: ["cloud", "mauve"],
            holidays: ["holidays", "sky"]
        };
        const list = [["2026-10-26", null, null, "holidays", "National Day"], ["2026-11-01", null, null, "holidays", "All Saints"], ["2026-11-05", "08:30", "09:30", "personal", "Physio"], ["2026-11-09", "10:00", "11:00", "work", "Planning"], ["2026-11-12", "18:00", "19:30", "family", "Parents' evening"], ["2026-11-14", "09:00", "15:00", "personal", "Hike"], ["2026-11-15", null, null, "holidays", "St. Leopold"], ["2026-11-16", "10:00", "11:30", "work", "Roadmap sync"], ["2026-11-17", "13:00", "14:00", "work", "Interview"], ["2026-11-18", "11:00", "12:00", "work", "Release 4.2"], ["2026-11-18", "17:30", "18:30", "personal", "Haircut"], ["2026-11-19", "09:00", "10:00", "work", "Vendor call"], ["2026-11-19", "16:30", "17:30", "family", "Kids' swimming"], ["2026-11-20", null, null, "family", "Mum's birthday"], ["2026-11-20", "09:30", "10:30", "work", "Sprint review", "Room Danube"], ["2026-11-20", "10:00", "11:00", "work", "1:1 with Lena"], ["2026-11-20", "12:30", "13:30", "personal", "Lunch with Sam", "Café Prückel"], ["2026-11-20", "14:00", "14:45", "personal", "Dentist", "Dr. Weber, Mariahilfer Str. 88, 1060 Vienna", "Check-up and cleaning. Bring the X-ray from March."], ["2026-11-20", "16:00", "17:00", "work", "Design review", "video call"], ["2026-11-20", "19:00", "21:00", "family", "Dinner at Mum's"], ["2026-11-21", "09:00", "11:00", "personal", "Farmers market"], ["2026-11-21", "15:00", "17:00", "family", "Kids' party"], ["2026-11-22", "11:00", "13:00", "family", "Brunch with Tom"], ["2026-11-25", null, "2026-11-28", "work", "Berlin conference"], ["2026-11-28", "16:00", "19:00", "family", "Advent market"], ["2026-11-30", "14:00", "15:00", "work", "Budget review"]];
        const out = [];
        list.forEach((e, i) => {
            const allDay = e[1] === null;
            out.push({
                id: "ev" + (100 + i),
                account: cal[e[3]][0],
                calendar: e[3],
                start: allDay ? e[0] : e[0] + "T" + e[1] + ":00" + tz,
                end: allDay ? (e[2] ?? e[0].slice(0, 8) + String(parseInt(e[0].slice(8)) + 1).padStart(2, "0")) : e[0] + "T" + e[2] + ":00" + tz,
                all_day: allDay,
                title: e[4],
                location: e[5] ?? "",
                notes: e[6] ?? "",
                recurring: false,
                editable: e[3] !== "holidays",
                color: cal[e[3]][1]
            });
        });
        // Climbing, Tuesdays 19:00-21:00 (repeating).
        for (const d of ["2026-10-27", "2026-11-03", "2026-11-10", "2026-11-17", "2026-11-24", "2026-12-01"])
            out.push({
                id: "climb" + d,
                account: "cloud",
                calendar: "personal",
                start: d + "T19:00:00" + tz,
                end: d + "T21:00:00" + tz,
                all_day: false,
                title: "Climbing",
                location: "Boulderbar",
                notes: "",
                recurring: true,
                editable: false,
                color: "#a6da95"
            });
        return out.filter(e => !calendarHidden.includes(e.calendar));
    }
    readonly property var calendarInfo: ({
            enable: true,
            week_start: "monday",
            time_format: "24h",
            edit: true,
            undo_sec: 6,
            default: {
                account: "cloud",
                calendar: "personal"
            },
            widget: {
                enable: true,
                monitor: "main",
                monitors: [],
                position: "top-left",
                size: "m",
                view: "agenda",
                look: "quiet",
                expand: true,
                follow: "covered",
                follow_monitors: [],
                follow_targets: [],
                shared_mark: "end"
            },
            lock: {
                look: "line+count",
                empty: "hidden"
            },
            sharing: "busy",
            private: "none",
            accounts: [
                {
                    name: "cloud",
                    status: "ok",
                    error: null,
                    offline_since: null,
                    web_url: "https://cloud.example.invalid/apps/calendar/",
                    last_sync: calendarNow.getTime() / 1000 - 120,
                    calendars: [
                        {
                            id: "personal",
                            name: "Personal",
                            color: "#a6da95",
                            enable: true,
                            writable: true,
                            shown: !calendarHidden.includes("personal")
                        },
                        {
                            id: "work",
                            name: "Work",
                            color: "peach",
                            enable: true,
                            writable: true,
                            shown: !calendarHidden.includes("work"),
                            shared: {
                                by: "you",
                                owner: null,
                                with: 3
                            }
                        },
                        {
                            id: "family",
                            name: "Family",
                            color: "mauve",
                            enable: true,
                            writable: true,
                            shown: !calendarHidden.includes("family"),
                            shared: {
                                by: "other",
                                owner: "Anna",
                                with: null
                            }
                        },
                        {
                            id: "contact_birthdays",
                            name: "Birthdays",
                            color: "yellow",
                            enable: false,
                            shown: false
                        }
                    ]
                },
                {
                    name: "holidays",
                    status: "ok",
                    error: null,
                    offline_since: null,
                    last_sync: calendarNow.getTime() / 1000 - 300,
                    calendars: [
                        {
                            id: "holidays",
                            name: "Holidays",
                            color: "sky",
                            enable: true,
                            writable: false,
                            shown: !calendarHidden.includes("holidays")
                        }
                    ]
                }
            ],
            from: "2026-09-01",
            to: "2027-12-01"
        })
}
