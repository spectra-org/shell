import QtQuick
import "../../core"
import "blocks"

// The Material Symbols glyph for a condition (WeatherFormat.symbol; clear
// has a night variant), filled, in tertiary. Empty for an unknown one.
//   condition, isDay: from the weather data
//   (Icon props: size, filled, color)
Icon {
    property string condition: ""
    property bool isDay: true

    name: WeatherFormat.symbol(condition, isDay)
    filled: true
    color: Theme.tertiary
}
