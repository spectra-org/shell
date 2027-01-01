import QtQuick
import Quickshell
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/calendar"

// Lock entry cards at "full" and "glance": now playing, weather,
// today (FakeCalendar.calendarNow: four events left), notifications since the lock
// (three apps) and batteries (a laptop and two peripherals). Fake data only.
Page {
    id: page

    readonly property var player: ({
            trackTitle: "Weightless",
            trackArtist: "Marconi Union",
            trackArtUrl: "file://" + Quickshell.shellDir + "/icons/covers/c2.png",
            isPlaying: true,
            canTogglePlaying: true,
            canGoNext: true,
            canGoPrevious: true
        })
    readonly property var weather: ({
            condition: "cloudy",
            is_day: true,
            temp: 8.2,
            high: 11,
            low: 3
        })
    readonly property var notes: [
        {
            app: "Signal",
            time: 2000000000
        },
        {
            app: "Signal",
            time: 2000000000
        },
        {
            app: "Signal",
            time: 2000000000
        },
        {
            app: "Thunderbird",
            time: 2000000000
        },
        {
            app: "Thunderbird",
            time: 2000000000
        },
        {
            app: "Nextcloud",
            time: 2000000000
        }
    ]
    readonly property var batteries: [
        {
            kind: "laptop",
            name: "",
            level: 0.82,
            charging: false,
            glyph: "battery_5_bar",
            time: 11520
        },
        {
            kind: "mouse",
            name: "MX Master 3S",
            level: 0.64,
            charging: false
        },
        {
            kind: "headset",
            name: "WH-1000XM5",
            level: 0.12,
            charging: false
        }
    ]

    Grid {
        columns: 3
        columnSpacing: Look.space.xxl
        rowSpacing: Look.space.xl

        Item {
            width: 1
            height: 1
        }
        Label {
            role: "label"
            text: "full"
        }
        Label {
            role: "label"
            text: "glance"
        }

        Label {
            role: "label"
            text: "media"
        }
        LockMediaCard {
            privacy: "full"
            player: page.player
        }
        LockMediaCard {
            privacy: "glance"
            player: page.player
        }

        Label {
            role: "label"
            text: "weather"
        }
        LockWeatherCard {
            privacy: "full"
            current: page.weather
        }
        LockWeatherCard {
            privacy: "glance"
            current: page.weather
        }

        Label {
            role: "label"
            text: "calendar"
        }
        LockCalendarCard {
            privacy: "full"
        }
        LockCalendarCard {
            privacy: "glance"
        }

        Label {
            role: "label"
            text: "notifications"
        }
        LockNotifCard {
            privacy: "full"
            items: page.notes
            since: 0
        }
        LockNotifCard {
            privacy: "glance"
            items: page.notes
            since: 0
        }

        Label {
            role: "label"
            text: "battery"
        }
        LockBatteryCard {
            privacy: "full"
            devices: page.batteries
        }
        LockBatteryCard {
            privacy: "glance"
            devices: page.batteries
        }

        Label {
            role: "label"
            text: "nothing today"
        }
        LockCalendarCard {
            privacy: "full"
            pending: []
        }
        Item {
            width: 1
            height: 1
        }
    }
}
