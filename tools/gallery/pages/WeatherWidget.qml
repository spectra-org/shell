import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The weather widget card, fresh and stale.
Page {
    Column {
        spacing: Look.space.xl
        WeatherWidgetContent {
            width: 360
            current: FakeWeather.weatherCurrent
            hourly: FakeWeather.weatherHourly
            name: "Vienna"
            stale: false
        }
        WeatherWidgetContent {
            width: 360
            current: FakeWeather.weatherCurrent
            hourly: FakeWeather.weatherHourly
            name: "Vienna"
            stale: true
        }
    }
}
