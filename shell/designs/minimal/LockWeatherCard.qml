import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../modules/weather"
import "blocks"
import "weather"

// Weather on the lock, like the dock's tile: WeatherNow, the condition glyph in
// the corner over a soft light of the condition (the card's backdrop), the
// temperature; "full" adds the condition, feels like and high/low. No city, no
// clicks.
//   privacy: "full" | "glance"
//   current: the current conditions (default: Weather.current)
LockCard {
    id: card

    property string privacy: "full"
    property var current: Weather.current
    readonly property point glow: {
        now.y;
        card.width;
        card.height;
        return now.mapToItem(card, now.glyphX, now.glyphY);
    }

    icon: "partly_cloudy_day"
    label: "Weather"

    backdrop: WeatherGlow {
        anchors.fill: parent
        condition: card.current?.condition ?? ""
        isDay: card.current?.is_day ?? true
        stale: WeatherFormat.stale
        glowX: card.glow.x
        glowY: card.glow.y
    }

    WeatherNow {
        id: now
        Layout.fillWidth: true
        Layout.preferredHeight: implicitHeight
        current: card.current
        stale: WeatherFormat.stale
        detail: card.privacy === "full"
        extra: WeatherFormat.highLow(card.current?.high, card.current?.low)
    }
}
