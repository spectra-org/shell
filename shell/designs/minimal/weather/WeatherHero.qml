import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The "hero" look: the place and the report time, then the big temperature, the
// condition as a headline with high, low and feels like on one line (wind,
// humidity and sunset under it when wide), the glyph large on the right in
// the condition's colour; the forecast under it. The tint is drawn by the
// card (WeatherTint). Set `width`.
//   (WeatherLookBase's inputs)
//   glyphCenter: (read) where the glyph sits, for the tint's light
WeatherLookBase {
    id: root

    readonly property point glyphCenter: Qt.point(glyph.x + glyph.width / 2, hero.y + glyph.y + glyph.height / 2)

    WeatherPlace {
        width: parent.width
        look: root
    }

    Item {
        id: hero
        width: parent.width
        height: Math.max(temp.implicitHeight, glyph.height, facts.implicitHeight)

        Label {
            id: temp
            anchors.verticalCenter: parent.verticalCenter
            role: WeatherLook.heroRole
            tabular: true
            color: root.stale ? Theme.outline : Theme.onSurface
            text: WeatherFormat.degrees(root.current?.temp)
        }
        Column {
            id: facts
            anchors.left: temp.right
            anchors.leftMargin: Look.space.lg
            anchors.right: glyph.left
            anchors.rightMargin: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.xs

            Label {
                width: parent.width
                role: "headline"
                elide: Text.ElideRight
                font.capitalization: Font.Capitalize
                text: root.current?.condition ?? ""
            }
            Label {
                width: parent.width
                role: "body"
                tabular: true
                color: Theme.onSurfaceVariant
                elide: Text.ElideRight
                text: [WeatherFormat.highLow(root.current?.high, root.current?.low), root.current ? "feels " + WeatherFormat.degrees(root.current?.feels_like) : ""].filter(s => s !== "").join(" · ")
            }
            Row {
                visible: root.wide
                spacing: Look.space.md
                Repeater {
                    model: root.facts.filter(f => f.label !== "today")
                    Row {
                        required property var modelData
                        spacing: Look.space.xs
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: parent.modelData.icon
                            size: Look.icon.sm
                            color: Theme.onSurfaceVariant
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "caption"
                            tabular: true
                            color: Theme.onSurfaceVariant
                            text: parent.modelData.label === "sunset" ? "sunset " + parent.modelData.value : parent.modelData.value
                        }
                    }
                }
            }
        }
        WeatherGlyph {
            id: glyph
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            size: root.wide ? WeatherLook.heroGlyph : WeatherLook.heroGlyphSmall
            condition: root.current?.condition ?? ""
            isDay: root.current?.is_day ?? true
            color: root.stale ? Theme.outline : root.tone.glyph
        }
    }

    WeatherForecast {
        width: parent.width
        mode: root.hours
        showDays: root.showDays
        hourly: root.hourly
        daily: root.daily
    }
}
