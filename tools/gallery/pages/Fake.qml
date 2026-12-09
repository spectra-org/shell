pragma Singleton

import Quickshell
import QtQuick

// Fake data for the gallery pages (protocol shapes, see docs/protocol.md).
Singleton {
    id: root

    readonly property real nowSec: Date.now() / 1000

    readonly property var notifications: [
        {
            id: 1,
            app: "Vesktop",
            summary: "Alex",
            body: "Are we still on for tonight? I can bring the second controller.",
            time: nowSec - 60,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: [
                {
                    key: "default",
                    label: "Open"
                },
                {
                    key: "reply",
                    label: "Reply"
                },
                {
                    key: "read",
                    label: "Mark read"
                }
            ]
        },
        {
            id: 2,
            app: "System",
            summary: "Mouse battery at 5%",
            body: "G Pro turns off in about 10 minutes.",
            time: nowSec - 5,
            urgency: "critical",
            category: "device",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: [
                {
                    key: "ok",
                    label: "Got it"
                }
            ]
        },
        {
            id: 3,
            app: "Firefox",
            summary: "Download finished",
            body: "spectra-0.4.tar.gz (12 MB) was saved to Downloads.",
            time: nowSec - 1800,
            urgency: "low",
            category: "transfer.complete",
            desktop_entry: "firefox",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 4,
            app: "Calendar",
            summary: "Stand-up in 10 minutes",
            body: "Daily sync · Room 3 and online. A longer body that wraps onto more lines so the line limit and the spacing between lines can be checked at a glance.",
            time: nowSec - 7200,
            urgency: "normal",
            category: "",
            desktop_entry: "org.gnome.Calendar",
            image: "",
            icon: "",
            actions: [
                {
                    key: "join",
                    label: "Join"
                }
            ]
        }
    ]

    readonly property var weatherCurrent: ({
            temp: 8.4,
            feels_like: 5.9,
            condition: "cloudy",
            is_day: true,
            high: 11,
            low: 3,
            humidity: 81,
            wind: 14,
            // At the gallery's fixed now (the bar clock's), so pictures repeat.
            updated: calendarNow.getTime() / 1000 - 600
        })

    // History: several apps, one critical entry, entries from
    // yesterday and older (local midnight based, so the sections show).
    readonly property real todaySec: {
        const d = new Date();
        return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime() / 1000;
    }
    readonly property var history: [
        {
            id: 21,
            app: "System",
            summary: "Mouse battery at 5%",
            body: "G Pro turns off in about 10 minutes.",
            time: nowSec - 30,
            urgency: "critical",
            category: "device",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: [
                {
                    key: "default",
                    label: "Open"
                },
                {
                    key: "ok",
                    label: "Got it"
                }
            ]
        },
        {
            id: 20,
            app: "Vesktop",
            summary: "Alex",
            body: "Are we still on for tonight? I can bring the second controller.",
            time: nowSec - 120,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: [
                {
                    key: "default",
                    label: "Open"
                }
            ]
        },
        {
            id: 19,
            app: "Signal",
            summary: "Mum",
            body: "Call me when you have a minute.",
            time: nowSec - 900,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "signal",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 18,
            app: "Vesktop",
            summary: "Sam",
            body: "Patch notes are out, the new map looks great.",
            time: nowSec - 1500,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 17,
            app: "Firefox",
            summary: "Download finished",
            body: "nixos-26.11.iso",
            time: nowSec - 2400,
            urgency: "low",
            category: "transfer.complete",
            desktop_entry: "firefox",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 31,
            app: "Zen",
            summary: "New message from Proton",
            body: "Your invoice for November is ready.",
            time: nowSec - 2700,
            urgency: "normal",
            category: "",
            desktop_entry: "zen",
            image: "/nonexistent/proton.png",
            icon: "",
            actions: []
        },
        {
            id: 30,
            app: "Zen",
            summary: "Pull request merged",
            body: "spectra #61: history looks",
            time: nowSec - 2800,
            urgency: "normal",
            category: "",
            desktop_entry: "zen",
            image: "/nonexistent/github.png",
            icon: "",
            actions: []
        },
        {
            id: 29,
            app: "Zen",
            summary: "Proton Mail",
            body: "2 new messages in Inbox",
            time: nowSec - 2900,
            urgency: "normal",
            category: "",
            desktop_entry: "zen",
            image: "/nonexistent/proton.png",
            icon: "",
            actions: []
        },
        {
            id: 16,
            app: "Nextcloud",
            summary: "All files synced",
            body: "12 files updated in Documents",
            time: nowSec - 3000,
            urgency: "normal",
            category: "",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 15,
            app: "Vesktop",
            summary: "Alex",
            body: "Lobby is open whenever you are ready.",
            time: nowSec - 3300,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 25,
            app: "Vesktop",
            summary: "Sam",
            body: "gg",
            time: todaySec - 3600,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 24,
            app: "Vesktop",
            summary: "Alex",
            body: "Same time tomorrow?",
            time: todaySec - 2 * 3600,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 14,
            app: "Signal",
            summary: "Jo",
            body: "Thanks for the photos!",
            time: todaySec - 3 * 3600,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "signal",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 13,
            app: "System",
            summary: "Rebuild finished",
            body: "nixos-rebuild switch took 3 min",
            time: todaySec - 5 * 3600,
            urgency: "normal",
            category: "",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 12,
            app: "Nextcloud",
            summary: "Sync paused",
            body: "The server could not be reached.",
            time: todaySec - 3 * 86400,
            urgency: "normal",
            category: "",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: []
        }
    ]
    // A phone message from KDE Connect that takes an inline reply (PN3):
    // the "inline-reply" action and the placeholder hint, as kdeconnectd
    // sends them through KNotifications.
    readonly property var phoneMessage: ({
            id: 140,
            app: "KDE Connect",
            summary: "Mara Lindqvist",
            body: "Are we still on for Friday? I can bring the board game if you want",
            time: nowSec - 30,
            urgency: "normal",
            category: "",
            desktop_entry: "org.kde.kdeconnect.daemon",
            image: pics + "avatar-M.png",
            icon: "",
            reply_placeholder: "Reply to Mara Lindqvist…",
            actions: [
                {
                    key: "read",
                    label: "Mark as read"
                },
                {
                    key: "inline-reply",
                    label: "Reply"
                }
            ]
        })

    // History stacks and caelestia: the mockup's 19 notifications, with
    // avatars (Vesktop, Signal), a sent picture, a screenshot preview, a
    // critical battery, Spectra Music now playing, a calendar reminder,
    // Firefox per website (split_by_image in state()), Steam.
    readonly property string pics: Quickshell.shellDir + "/icons/pictures/"
    readonly property var history3: [
        {
            id: 119,
            app: "System",
            summary: "Mouse battery at 5%",
            body: "G Pro turns off in about 10 minutes.",
            time: nowSec - 20,
            urgency: "critical",
            category: "device",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: [
                {
                    key: "ok",
                    label: "Got it"
                }
            ]
        },
        {
            id: 118,
            app: "Spectra Music",
            summary: "Glass Harbour",
            body: "Night Pilots · Low Tide Choir",
            time: nowSec - 70,
            urgency: "low",
            category: "",
            desktop_entry: "spectra-music",
            image: Quickshell.shellDir + "/icons/covers/c3.png",
            icon: "",
            actions: []
        },
        {
            id: 117,
            app: "Vesktop",
            summary: "Alex",
            body: "Are we still on for tonight? I can bring the second controller. Lobby opens at 20:00, same server as last week.",
            time: nowSec - 120,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "avatar-A.png",
            icon: "",
            actions: [
                {
                    key: "default",
                    label: "Open"
                },
                {
                    key: "reply",
                    label: "Reply"
                },
                {
                    key: "read",
                    label: "Mark read"
                }
            ]
        },
        {
            id: 116,
            app: "Vesktop",
            summary: "Mira",
            body: "sent a picture",
            time: nowSec - 180,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "sunset.png",
            icon: "",
            actions: [
                {
                    key: "default",
                    label: "Open"
                }
            ]
        },
        {
            id: 115,
            app: "Screenshot",
            summary: "Screenshot saved",
            body: "Copied to the clipboard · 2560×1440",
            time: nowSec - 240,
            urgency: "normal",
            category: "transfer.complete",
            desktop_entry: "",
            image: pics + "screenshot.png",
            icon: "",
            actions: [
                {
                    key: "default",
                    label: "Open"
                },
                {
                    key: "edit",
                    label: "Edit"
                },
                {
                    key: "folder",
                    label: "Folder"
                }
            ]
        },
        {
            id: 114,
            app: "Vesktop",
            summary: "Sam",
            body: "Patch notes are out, the new map looks great.",
            time: nowSec - 300,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "avatar-S.png",
            icon: "",
            actions: [
                {
                    key: "default",
                    label: "Open"
                },
                {
                    key: "reply",
                    label: "Reply"
                },
                {
                    key: "read",
                    label: "Mark read"
                }
            ]
        },
        {
            id: 113,
            app: "Calendar",
            summary: "Dentist in 15 min",
            body: "15:30–16:00 · Mariahilfer Str. 88\nBring the insurance card.",
            time: nowSec - 720,
            urgency: "normal",
            category: "",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: [
                {
                    key: "snooze",
                    label: "Snooze 10 min"
                },
                {
                    key: "default",
                    label: "Open"
                }
            ]
        },
        {
            id: 112,
            app: "Vesktop",
            summary: "Alex",
            body: "Lobby is open whenever you are ready.",
            time: nowSec - 900,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "avatar-A.png",
            icon: "",
            actions: []
        },
        {
            id: 111,
            app: "Firefox",
            summary: "Pull request merged",
            body: "spectra #61: history looks",
            time: nowSec - 1500,
            urgency: "normal",
            category: "",
            desktop_entry: "firefox",
            image: Quickshell.shellDir + "/icons/covers/c1.png",
            icon: "",
            actions: [
                {
                    key: "default",
                    label: "Open"
                }
            ]
        },
        {
            id: 110,
            app: "Firefox",
            summary: "Review requested",
            body: "spectra #64: special workspaces",
            time: nowSec - 1700,
            urgency: "normal",
            category: "",
            desktop_entry: "firefox",
            image: Quickshell.shellDir + "/icons/covers/c1.png",
            icon: "",
            actions: []
        },
        {
            id: 109,
            app: "Firefox",
            summary: "New message from Proton",
            body: "Your invoice for November is ready.",
            time: nowSec - 1900,
            urgency: "normal",
            category: "",
            desktop_entry: "firefox",
            image: Quickshell.shellDir + "/icons/covers/c6.png",
            icon: "",
            actions: []
        },
        {
            id: 108,
            app: "Steam",
            summary: "Jo is now playing",
            body: "Deep Rock Galactic",
            time: nowSec - 2400,
            urgency: "normal",
            category: "",
            desktop_entry: "steam",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 107,
            app: "Steam",
            summary: "Download complete",
            body: "Baldur's Gate 3 is ready to play",
            time: nowSec - 2700,
            urgency: "normal",
            category: "transfer.complete",
            desktop_entry: "steam",
            image: "",
            icon: "",
            actions: [
                {
                    key: "default",
                    label: "Play"
                }
            ]
        },
        {
            id: 106,
            app: "Signal",
            summary: "Mum",
            body: "Call me when you have a minute.",
            time: nowSec - 3600,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "signal",
            image: pics + "avatar-K.png",
            icon: "",
            actions: [
                {
                    key: "default",
                    label: "Open"
                }
            ]
        },
        {
            id: 105,
            app: "Signal",
            summary: "Jo",
            body: "Thanks for the photos!",
            time: nowSec - 4000,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "signal",
            image: pics + "avatar-J.png",
            icon: "",
            actions: []
        },
        {
            id: 104,
            app: "Firefox",
            summary: "Night Pilots uploaded",
            body: "Live at Harbour Hall (full set)",
            time: nowSec - 5200,
            urgency: "normal",
            category: "",
            desktop_entry: "firefox",
            image: Quickshell.shellDir + "/icons/covers/c4.png",
            icon: "",
            actions: []
        },
        {
            id: 103,
            app: "Nextcloud",
            summary: "All files synced",
            body: "12 files updated in Documents",
            time: nowSec - 7200,
            urgency: "low",
            category: "",
            desktop_entry: "",
            image: "",
            icon: "",
            actions: []
        },
        {
            id: 102,
            app: "Vesktop",
            summary: "Sam",
            body: "gg",
            time: nowSec - 9000,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "avatar-S.png",
            icon: "",
            actions: []
        },
        {
            id: 101,
            app: "Vesktop",
            summary: "Jo",
            body: "gg, same time tomorrow?",
            time: todaySec - 2 * 3600,
            urgency: "normal",
            category: "im.received",
            desktop_entry: "vesktop",
            image: pics + "avatar-J.png",
            icon: "",
            actions: []
        }
    ]
    readonly property var weatherHourly: {
        const c = ["cloudy", "cloudy", "rain", "rain", "cloudy", "clear", "clear", "cloudy", "fog", "fog", "cloudy", "clear"];
        const out = [];
        for (let i = 0; i < 12; i++)
            out.push({
                time: "2026-11-19T" + String((14 + i) % 24).padStart(2, "0") + ":00",
                temp: 9 - i * 0.6,
                condition: c[i],
                precip: [10, 20, 70, 85, 40, 5, 0, 10, 20, 30, 15, 0][i]
            });
        return out;
    }
    readonly property var weatherDaily: {
        const c = ["cloudy", "rain", "clear", "snow", "storm", "cloudy", "clear"];
        const out = [];
        for (let i = 0; i < 7; i++)
            out.push({
                date: "2026-11-" + (19 + i),
                condition: c[i],
                high: 11 - i,
                low: 3 - i,
                sunrise: "2026-11-" + (19 + i) + "T07:12",
                sunset: "2026-11-" + (19 + i) + "T16:21"
            });
        return out;
    }
    // The user's evening (Berlin, clear night, no rain) and a rainy
    // day, for the widget looks.
    readonly property var weatherNight: ({
            temp: 2.2,
            feels_like: -1.8,
            condition: "clear",
            is_day: false,
            high: 5,
            low: 0,
            humidity: 81,
            wind: 12,
            updated: nowSec - 300
        })
    readonly property var weatherNightHourly: {
        const t = [2, 1, 1, 0, 0, -1, -1, -1, -2, -2, -2, -3];
        const c = ["clear", "clear", "clear", "cloudy", "cloudy", "cloudy", "cloudy", "cloudy", "clear", "clear", "clear", "clear"];
        return t.map((v, i) => ({
                    time: "2026-11-22T" + String((17 + i) % 24).padStart(2, "0") + ":00",
                    temp: v,
                    condition: c[i],
                    precip: 0
                }));
    }
    readonly property var weatherNightDaily: {
        const d = [["22", "clear", 5, 0], ["23", "clear", 5, 0], ["24", "cloudy", 6, 1], ["25", "rain", 4, -1], ["26", "cloudy", 5, 0], ["27", "fog", 4, -1], ["28", "clear", 6, 0], ["29", "rain", 7, 2]];
        return d.map(x => ({
                    date: "2026-11-" + x[0],
                    condition: x[1],
                    high: x[2],
                    low: x[3],
                    sunrise: "2026-11-" + x[0] + "T07:58",
                    sunset: "2026-11-" + x[0] + "T16:21"
                }));
    }
    readonly property var weatherRain: ({
            temp: 8.4,
            feels_like: 5.9,
            condition: "rain",
            is_day: true,
            high: 11,
            low: 3,
            humidity: 92,
            wind: 18,
            updated: nowSec - 600
        })
    readonly property var weatherStale: Object.assign({}, weatherNight, {
        updated: nowSec - 7200
    })

    readonly property var weatherInfo: ({
            enable: true,
            units: "metric",
            name: "Vienna",
            credit: "Weather data by Open-Meteo.com",
            current: weatherCurrent,
            stale: false,
            widget: {
                enable: true,
                monitor: "main",
                monitors: [],
                position: "top-right",
                size: 360
            },
            hidden: false
        })

    // Launcher results: coloured squares as app icons (no icon theme
    // here), one without an icon, one with a generic name only.
    function appIcon(c) {
        return "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72"><rect width="72" height="72" rx="20" fill="' + c + '"/></svg>');
    }
    readonly property var launcherResults: [
        {
            id: "firefox",
            name: "Firefox",
            comment: "Web browser",
            icon: appIcon("#f5a97f")
        },
        {
            id: "files",
            name: "Files",
            comment: "Access and organize files",
            icon: appIcon("#8aadf4")
        },
        {
            id: "figma",
            name: "Figma",
            comment: "Collaborative interface design tool",
            icon: appIcon("#c6a0f6")
        },
        {
            id: "flatseal",
            name: "Flatseal",
            comment: "Manage Flatpak permissions",
            icon: appIcon("#8bd5ca")
        },
        {
            id: "freecad",
            name: "FreeCAD",
            comment: "Feature based parametric modeler",
            icon: appIcon("#eed49f")
        },
        {
            id: "foot",
            name: "foot",
            comment: "Fast, lightweight and minimalistic Wayland terminal emulator, with a description long enough to be elided",
            icon: appIcon("#a6da95")
        },
        {
            id: "font-viewer",
            name: "Fonts",
            comment: "",
            genericName: "Font Viewer",
            icon: ""
        },
        {
            id: "feh",
            name: "feh",
            comment: "Image viewer",
            icon: appIcon("#ed8796")
        },
        {
            id: "fractal",
            name: "Fractal",
            comment: "Chat on Matrix",
            icon: appIcon("#91d7e3")
        }
    ]
    readonly property var launcherFavourites: new Set(["firefox", "foot"])

    readonly property var wallpapers: [
        {
            path: "/nonexistent/forest.jpg",
            rel: "nature/forest.jpg"
        },
        {
            path: "/nonexistent/lake.jpg",
            rel: "nature/lake at dawn.jpg"
        },
        {
            path: "/nonexistent/city.jpg",
            rel: "city/night.jpg"
        },
        {
            path: "/nonexistent/space.jpg",
            rel: "space/nebula.png"
        },
        {
            path: "/nonexistent/abstract.jpg",
            rel: "abstract/waves.png"
        }
    ]

    function samples(base, amp, phase) {
        const out = [];
        for (let i = 0; i < 60; i++)
            out.push(Math.max(0, Math.min(100, base + amp * Math.sin(i / 5 + phase) + (i % 7) * 2)));
        return out;
    }

    readonly property var workspaceSlots: [
        {
            id: 1,
            label: "1",
            active: false,
            occupied: true,
            symbols: ["public"]
        },
        {
            id: 2,
            label: "2",
            active: true,
            occupied: true,
            symbols: ["terminal", "code"]
        },
        {
            id: 3,
            label: "3",
            active: false,
            occupied: false,
            symbols: []
        },
        {
            id: 4,
            label: "4",
            active: false,
            occupied: true,
            symbols: ["sports_esports"]
        },
        {
            id: 5,
            label: "5",
            active: false,
            occupied: false,
            symbols: []
        }
    ]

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

    // The daemon state the gallery runs with: the look (style, font), the
    // weather (bar chip, lock entry) and the lock view config.
    function state(style, font) {
        return {
            type: "state",
            look: {
                style: style,
                font: font
            },
            notifications: {
                history: {
                    look: "stacks",
                    place: "drawer",
                    split_by_image: ["zen", "firefox"],
                    no_split: []
                },
                dnd: false,
                reply: true
            },
            modes: [],
            weather: weatherInfo,
            calendar: calendarInfo,
            lock: {
                enable: true,
                default: {
                    entries: ["clock", "date", "weather", "calendar", "media", "notifications", "battery", "password"],
                    background: "wallpaper",
                    color: "#1e2030",
                    blur: 32
                },
                monitors: {},
                input: "all",
                input_monitors: [],
                pam_dir: null,
                animation: false,
                lock_from: "black",
                unlock_to: "black",
                animation_look: "blur",
                layout: "split",
                widgets: "cards",
                privacy: {
                    media: "full",
                    weather: "full",
                    calendar: "full",
                    notifications: "glance",
                    battery: "full"
                }
            }
        };
    }
}
