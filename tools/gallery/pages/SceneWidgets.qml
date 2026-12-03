import QtQuick
import "../shell/designs/minimal"

// The player and the weather as floating widgets (place "float") on the
// hero desk without the dock, one scene per corner (the docs site, 147):
// as DesktopWidget puts them, Look.widgetEdge inside the area the bar
// leaves; "center" in the middle of it.
Page {
    id: page

    readonly property var spots: ["top-left", "top-right", "center", "bottom-left", "bottom-right"]

    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: page.spots.map(s => ["media", s]).concat(page.spots.map(s => ["weather", s]))

            SceneCase {
                id: c
                required property var modelData
                readonly property string spot: modelData[1]
                label: modelData[0] + " " + spot

                SceneDesktop {
                    id: desk
                    dock: false

                    overlay: Item {
                        id: widget
                        anchors.fill: parent

                        readonly property Item card: c.modelData[0] === "media" ? mediaCard : weatherCard
                        readonly property real lead: desk.barReserve + Look.widgetEdge
                        readonly property real cx: c.spot.endsWith("left") ? lead : c.spot.endsWith("right") ? desk.width - Look.widgetEdge - card.width : (lead - Look.widgetEdge + desk.width - card.width) / 2
                        readonly property real cy: c.spot.startsWith("top") ? Look.widgetEdge : c.spot.startsWith("bottom") ? desk.height - Look.widgetEdge - card.height : (desk.height - card.height) / 2

                        MediaWidgetContent {
                            id: mediaCard
                            visible: c.modelData[0] === "media"
                            x: widget.cx
                            y: widget.cy
                            width: 360
                            player: desk.player
                            players: [desk.player]
                        }
                        WeatherWidgetContent {
                            id: weatherCard
                            visible: c.modelData[0] === "weather"
                            x: widget.cx
                            y: widget.cy
                            width: 360
                        }
                    }
                }
            }
        }
    }
}
