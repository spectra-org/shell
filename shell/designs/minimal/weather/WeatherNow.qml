import QtQuick
import "../../../core"
import "../../../modules/weather"
import ".."
import "../blocks"

// The current conditions (the "tiles" look's big tile, the lock's weather card):
// the condition glyph in the top-right corner (no disc; WeatherGlow lights it
// from behind), the temperature (display, 40 light), under it the condition and
// feels like. Set `width`; the height is the content's (or set it: the text
// centres).
//   current, stale
//   detail:   the condition line shows (false: temperature and glyph only)
//   extra:    one more quiet line under it ("" = none)
//   glyphX, glyphY: (read) the glyph's centre, for the glow
Item {
    id: root

    property var current: null
    property bool stale: false
    property bool detail: true
    property string extra: ""

    readonly property var tone: WeatherFormat.toneOf(current?.condition ?? "", current?.is_day ?? true)
    readonly property real glyphX: glyph.x + glyph.width / 2
    readonly property real glyphY: glyph.y + glyph.height / 2

    implicitHeight: Math.max(text.implicitHeight, WeatherLook.tileGlyph)

    WeatherGlyph {
        id: glyph
        anchors.right: parent.right
        y: 0
        size: WeatherLook.tileGlyph
        condition: root.current?.condition ?? ""
        isDay: root.current?.is_day ?? true
        color: root.stale ? Theme.outline : root.tone.glyph
    }
    Column {
        id: text
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - WeatherLook.tileGlyph - Look.space.sm
        spacing: Look.space.xs

        Label {
            role: "display"
            tabular: true
            color: root.stale ? Theme.outline : Theme.onSurface
            text: WeatherFormat.degrees(root.current?.temp)
        }
        Row {
            width: parent.width
            visible: root.detail && condition.text !== ""
            spacing: Look.space.xs
            Label {
                id: condition
                role: "bodyStrong"
                font.capitalization: Font.Capitalize
                text: root.current?.condition ?? ""
            }
            Label {
                width: Math.max(0, parent.width - condition.width - parent.spacing)
                visible: typeof root.current?.feels_like === "number"
                role: "body"
                color: Theme.onSurfaceVariant
                elide: Text.ElideRight
                text: "· feels " + WeatherFormat.degrees(root.current?.feels_like)
            }
        }
        Label {
            width: parent.width
            visible: root.detail && root.extra !== ""
            role: "caption"
            tabular: true
            color: Theme.onSurfaceVariant
            elide: Text.ElideRight
            text: root.extra
        }
    }
}
