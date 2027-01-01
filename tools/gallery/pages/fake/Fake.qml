pragma Singleton

import Quickshell
import QtQuick
import ".."

// The fake daemon state the gallery's pages start from.
Singleton {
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
            weather: FakeWeather.weatherInfo,
            calendar: FakeCalendar.calendarInfo,
            lock: {
                enable: true,
                default: {
                    entries: ["clock", "date", "password", "weather", "battery", "media", "calendar", "notifications"],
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
