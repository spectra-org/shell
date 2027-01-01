pragma Singleton

import Quickshell
import QtQuick
import ".."

// Fake weather as the daemon sends it: today's, the hours and days, and the
// widget looks' evening, rainy and stale states.
Singleton {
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
            updated: FakeCalendar.calendarNow.getTime() / 1000 - 600
        })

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
            updated: FakeNotifications.nowSec - 300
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
            updated: FakeNotifications.nowSec - 600
        })
    readonly property var weatherStale: Object.assign({}, weatherNight, {
        updated: FakeNotifications.nowSec - 7200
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
}
