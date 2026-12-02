import QtQuick
import "../../../modules/weather"
import ".."

// The base of the weather widget's looks (hero, tiles, minimal): the
// inputs, the width threshold, the condition's tone and the facts beside
// the temperature. Each look adds only its parts. Set `width`.
//   current, name, stale, hourly, daily, hours (WeatherForecast's mode),
//   showDays
//   facts: (read) high/low today, wind, humidity, sunset; those known
Column {
    property var current: null
    property string name: ""
    property bool stale: false
    property var hourly: []
    property var daily: []
    property string hours: "curve"
    property bool showDays: false

    readonly property bool wide: width >= Look.widgetWideAt
    readonly property var tone: WeatherFormat.toneOf(current?.condition ?? "", current?.is_day ?? true)
    readonly property string sunset: WeatherFormat.clock(daily[0]?.sunset)
    readonly property var facts: [
        {
            icon: "thermostat",
            value: WeatherFormat.highLow(current?.high, current?.low),
            label: "today"
        },
        {
            icon: "air",
            value: typeof current?.wind === "number" ? Math.round(current.wind) + " " + Weather.windUnit : "",
            label: "wind"
        },
        {
            icon: "humidity_percentage",
            value: typeof current?.humidity === "number" ? Math.round(current.humidity) + "%" : "",
            label: "humidity"
        },
        {
            icon: "wb_twilight",
            value: sunset,
            label: "sunset"
        }
    ].filter(f => f.value !== "")

    spacing: Look.spacing
}
