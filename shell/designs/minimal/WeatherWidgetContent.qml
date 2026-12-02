pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/weather"
import "blocks"
import "weather"

// Weather widget, the card: `[weather.widget] look` "hero" (the condition tints
// the top, a big temperature, the glyph large on the right), "tiles" (tiles like
// the home and lock cards) or "minimal" (one line and the temperature curve),
// with `hours` "curve"
//  "columns"
//  "toggle" under the first two. Set `width`;
// the height follows. WeatherWidget is the window around it (WidgetDockBody docks
// it: radius 0, no fill, the tint then fades in from the top).
//   current: current conditions or null (default: live)
//   hourly, daily: the forecast (default: live)
//   name:    place name ("" = none; default: live)
//   stale:   old data (default: live)
//   look, hours: (default: [weather.widget])
Surface {
    id: box

    property var current: Weather.current
    property var hourly: Weather.hourly
    property var daily: Weather.daily
    property string name: Weather.info.name ?? ""
    property bool stale: WeatherFormat.stale
    property string look: Weather.look
    property string hours: Weather.hours
    // The "toggle" hours start on their Days side (the gallery).
    property bool showDays: false

    height: (content.item?.implicitHeight ?? 0) + 2 * Look.padding
    radius: Look.radiusLarge
    floating: true

    WeatherTint {
        anchors.fill: parent
        visible: box.look === "hero" && box.current !== null && !box.stale
        radius: box.radius
        condition: box.current?.condition ?? ""
        isDay: box.current?.is_day ?? true
        glowX: Look.padding + (content.item?.glyphCenter?.x ?? width)
        glowY: Look.padding + (content.item?.glyphCenter?.y ?? 0)
    }

    Loader {
        id: content
        x: Look.padding
        y: Look.padding
        width: parent.width - 2 * Look.padding
        sourceComponent: box.look === "tiles" ? tiles : box.look === "minimal" ? minimal : hero
    }

    Component {
        id: hero
        WeatherHero {
            width: content.width
            current: box.current
            name: box.name
            stale: box.stale
            hourly: box.hourly
            daily: box.daily
            hours: box.hours
            showDays: box.showDays
        }
    }
    Component {
        id: tiles
        WeatherTiles {
            width: content.width
            current: box.current
            name: box.name
            stale: box.stale
            hourly: box.hourly
            daily: box.daily
            hours: box.hours
            showDays: box.showDays
        }
    }
    Component {
        id: minimal
        WeatherMinimal {
            width: content.width
            current: box.current
            name: box.name
            stale: box.stale
            hourly: box.hourly
        }
    }
}
