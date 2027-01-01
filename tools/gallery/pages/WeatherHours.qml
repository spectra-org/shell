pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/calendar"
import "../shell/designs/minimal/blocks"

// Weather hours and days (curve, columns, toggle; inside the hero look):
// docked (540 px, 12 hours) with rain, floating (360 px, 8 hours) at night;
// the toggle also with its
// Days side shown.
Page {
    Column {
        spacing: Look.space.xl

        Repeater {
            model: ["curve", "columns", "toggle"]

            Column {
                id: hoursRow
                required property string modelData
                spacing: Look.space.sm

                Label {
                    role: "title"
                    text: hoursRow.modelData
                }
                Row {
                    spacing: Look.space.xl

                    DockStrip {
                        WeatherWidgetContent {
                            width: CalendarLook.width.m
                            hours: hoursRow.modelData
                            look: "hero"
                            current: FakeWeather.weatherRain
                            hourly: FakeWeather.weatherHourly
                            daily: FakeWeather.weatherDaily
                            name: "Vienna"
                            stale: false
                            color: "transparent"
                            floating: false
                            bordered: false
                            radius: 0
                        }
                    }
                    WeatherWidgetContent {
                        width: 360
                        hours: hoursRow.modelData
                        look: "hero"
                        current: FakeWeather.weatherNight
                        hourly: FakeWeather.weatherNightHourly
                        daily: FakeWeather.weatherNightDaily
                        name: "Berlin"
                        stale: false
                    }
                    WeatherWidgetContent {
                        id: days
                        visible: hoursRow.modelData === "toggle"
                        width: 360
                        hours: "toggle"
                        look: "hero"
                        current: FakeWeather.weatherNight
                        hourly: FakeWeather.weatherNightHourly
                        daily: FakeWeather.weatherNightDaily
                        name: "Berlin"
                        stale: false
                        showDays: true
                    }
                }
            }
        }
    }
}
