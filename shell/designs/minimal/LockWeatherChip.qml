import QtQuick
import "../../core"
import "../../modules/weather"
import "blocks"

// Weather on the lock, like the dock's tile: a quiet chip, the condition glyph in the condition's
// colour, the temperature; "full" adds the condition and feels like.
// Stale: outline. No city and no clicks: anyone at the locked screen can
// read it.
//   privacy: "full" | "glance"
Pill {
    id: chip

    property string privacy: "full"
    readonly property var current: Weather.current
    readonly property string condition: current?.condition ?? ""
    readonly property var tone: WeatherFormat.toneOf(current?.condition ?? "", current?.is_day ?? true)
    readonly property string feels: typeof current?.feels_like === "number" ? " · feels " + WeatherFormat.degrees(current.feels_like) : ""

    orientation: Qt.Horizontal
    thickness: Look.control.sm
    padding: Look.space.md
    spacing: Look.space.sm
    color: Look.surfaceColor("high")

    WeatherGlyph {
        visible: name !== ""
        size: Look.icon.md
        condition: chip.current?.condition ?? ""
        isDay: chip.current?.is_day ?? true
        color: WeatherFormat.stale ? Theme.outline : chip.tone.glyph
    }
    Label {
        role: "bodyStrong"
        tabular: true
        color: WeatherFormat.stale ? Theme.outline : Theme.onSurface
        text: WeatherFormat.degrees(chip.current?.temp)
    }
    Label {
        visible: chip.privacy === "full" && text !== ""
        role: "caption"
        tabular: true
        color: Theme.onSurfaceVariant
        text: chip.condition === "" ? "" : chip.condition.charAt(0).toUpperCase() + chip.condition.slice(1) + chip.feels
    }
}
