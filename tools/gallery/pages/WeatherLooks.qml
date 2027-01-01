pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// Weather looks (all with the curve): per look
// docked in a 540 px section (the user's column, at night), floating on a
// clear day (the user's screenshot), floating on a rainy day,
// floating stale.
Page {
    Column {
        spacing: Look.space.xl

        Repeater {
            model: ["hero", "tiles", "minimal"]

            Column {
                id: lookRow
                required property string modelData
                spacing: Look.space.sm

                Label {
                    role: "title"
                    text: lookRow.modelData
                }
                Row {
                    spacing: Look.space.xl

                    DockStrip {
                        WeatherWidgetContent {
                            width: CalendarLook.width.m
                            look: lookRow.modelData
                            current: FakeWeather.weatherNight
                            hourly: FakeWeather.weatherNightHourly
                            daily: FakeWeather.weatherNightDaily
                            name: "Berlin"
                            stale: false
                            color: "transparent"
                            floating: false
                            bordered: false
                            radius: 0
                        }
                    }
                    WeatherWidgetContent {
                        width: 360
                        look: lookRow.modelData
                        current: Object.assign({}, FakeWeather.weatherNight, {
                            is_day: true
                        })
                        hourly: FakeWeather.weatherNightHourly
                        daily: FakeWeather.weatherNightDaily
                        name: "Berlin"
                        stale: false
                    }
                    WeatherWidgetContent {
                        width: 360
                        look: lookRow.modelData
                        current: FakeWeather.weatherRain
                        hourly: FakeWeather.weatherHourly
                        daily: FakeWeather.weatherDaily
                        name: "Vienna"
                        stale: false
                    }
                    WeatherWidgetContent {
                        width: 360
                        look: lookRow.modelData
                        current: FakeWeather.weatherStale
                        hourly: FakeWeather.weatherNightHourly
                        daily: FakeWeather.weatherNightDaily
                        name: "Berlin"
                        stale: true
                    }
                }
            }
        }
    }
}
