pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/media"
import ".."
import "../blocks"
import "../motion"

// The "tabs" switcher: slim 28 px tabs, one per player; the shown one carries its
// name (and a playing mark), the others their app glyph only (a playing
// one in the accent; hover shows the name as a tooltip-like label). A
// click shows and pins that player. Scrolls sideways when there are
// more than fit. Set `width`.
//   players, player
Item {
    id: root

    property var players: []
    property var player: null

    implicitHeight: Look.mediaTab
    visible: players.length > 0

    StyledFlickable {
        anchors.fill: parent
        contentWidth: row.implicitWidth
        flickableDirection: Flickable.HorizontalFlick
        clip: true

        Row {
            id: row
            spacing: Look.space.xs

            Repeater {
                model: root.players

                ButtonBase {
                    id: tab
                    required property var modelData
                    readonly property bool shown: modelData === root.player
                    readonly property bool wide: shown || hovered

                    width: wide ? content.implicitWidth + 2 * Look.space.sm : Look.mediaTab
                    height: Look.mediaTab
                    radius: Look.radiusFull
                    fill: shown ? Theme.secondaryContainer : Look.surfaceColor("high")
                    contentColor: shown ? Theme.onSecondaryContainer : Theme.onSurfaceVariant
                    Accessible.name: Media.labelOf(modelData, root.players)
                    onClicked: Media.pin(modelData)

                    Behavior on width {
                        SmallAnim {}
                    }

                    Row {
                        id: content
                        anchors.centerIn: parent
                        spacing: Look.space.xs

                        MediaGlyph {
                            anchors.verticalCenter: parent.verticalCenter
                            player: tab.modelData
                            size: Look.icon.sm
                            color: !tab.shown && tab.modelData?.isPlaying ? Theme.primary : tab.contentColor
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: tab.wide
                            role: "label"
                            color: tab.contentColor
                            text: Media.labelOf(tab.modelData, root.players)
                        }
                        Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: tab.shown && (tab.modelData?.isPlaying ?? false)
                            name: "graphic_eq"
                            size: Look.icon.sm
                            color: Theme.primary
                        }
                    }
                }
            }
        }
    }
}
