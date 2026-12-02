import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The "minimal" look, one line: the glyph, the temperature, the condition
// with high/low and the place; under it only the temperature curve to the
// last hour shown and its value there. No days, no rain (`hours` doesn't
// apply). Set `width`.
//   current, name, stale, hourly (WeatherLookBase's)
WeatherLookBase {
    id: root

    readonly property var shown: hourly.slice(0, wide ? 12 : 8)
    readonly property var last: shown[shown.length - 1] ?? null

    Item {
        width: parent.width
        height: Math.max(glyph.height, temp.implicitHeight)

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.md

            WeatherGlyph {
                id: glyph
                anchors.verticalCenter: parent.verticalCenter
                size: Look.icon.xl
                condition: root.current?.condition ?? ""
                isDay: root.current?.is_day ?? true
                color: root.stale ? Theme.outline : root.tone.glyph
            }
            Label {
                id: temp
                anchors.verticalCenter: parent.verticalCenter
                role: "display"
                tabular: true
                color: root.stale ? Theme.outline : Theme.onSurface
                text: WeatherFormat.degrees(root.current?.temp)
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Label {
                    role: "title"
                    font.capitalization: Font.Capitalize
                    text: root.current?.condition ?? ""
                }
                Label {
                    role: "caption"
                    tabular: true
                    color: Theme.onSurfaceVariant
                    text: [WeatherFormat.highLow(root.current?.high, root.current?.low), root.name].filter(s => s !== "").join(" · ")
                }
            }
        }
        WeatherCorner {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.stale
            current: root.current
            stale: root.stale
        }
    }

    Item {
        width: parent.width
        height: Look.control.md
        visible: root.shown.length > 1

        Label {
            id: now
            anchors.verticalCenter: parent.verticalCenter
            role: "caption"
            color: Theme.outline
            text: "Now"
        }
        WeatherCurve {
            anchors.left: now.right
            anchors.leftMargin: Look.space.sm
            anchors.right: end.left
            anchors.rightMargin: Look.space.sm
            height: parent.height
            labels: false
            temps: root.shown.map(h => h.temp)
        }
        Label {
            id: end
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            role: "caption"
            tabular: true
            color: Theme.onSurfaceVariant
            text: root.last ? WeatherFormat.degrees(root.last.temp) + " at " + WeatherFormat.hour(root.last.time) : ""
        }
    }
}
