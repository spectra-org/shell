pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/media"
import ".."
import "../blocks"
import "../motion"

// The "bubbles" switcher: the players as small overlapping app bubbles in the
// cover's corner on a pill of the card's colour, the shown one filled; hovering
// spreads them apart, a click on one shows and pins it. At rest they overlap only
// so far that every glyph stays whole, less when they would pass `maxWidth`.
// With one player: nothing.
//   players, player
//   maxWidth: the most the resting row may take (the cover's width)
Item {
    id: root

    property var players: []
    property var player: null
    property real maxWidth: Infinity

    readonly property bool spread: hover.hovered
    readonly property real restStep: Math.min(Look.mediaBubble * Look.mediaBubbleStep, players.length > 1 ? (maxWidth - Look.mediaBubble) / (players.length - 1) : Infinity)
    readonly property real step: spread ? Look.mediaBubble + Look.space.xs : Math.max(Look.mediaBubble / 2, restStep)

    visible: players.length > 1
    implicitWidth: Look.mediaBubble + (players.length - 1) * step
    implicitHeight: Look.mediaBubble

    Behavior on implicitWidth {
        SmallAnim {}
    }

    HoverHandler {
        id: hover
    }

    // One pill of the card's colour holds the bubbles, so they read as a control on
    // the art, not an accident.
    Rectangle {
        x: -Look.space.xs
        y: -Look.space.xs
        width: root.implicitWidth + 2 * Look.space.xs
        height: root.implicitHeight + 2 * Look.space.xs
        radius: height / 2
        color: Qt.alpha(Look.surfaceColor("normal"), Look.mediaBubbleBack)
    }

    Repeater {
        model: root.players

        ButtonBase {
            id: bubble
            required property var modelData
            required property int index
            readonly property bool shown: modelData === root.player

            x: index * root.step
            z: shown ? root.players.length : root.players.length - index
            width: Look.mediaBubble
            height: Look.mediaBubble
            fill: shown ? Theme.primary : Look.surfaceColor("high")
            contentColor: shown ? Theme.onPrimary : (modelData?.isPlaying ? Theme.primary : Theme.onSurfaceVariant)
            Accessible.name: Media.labelOf(modelData, root.players)
            onClicked: Media.pin(modelData)

            Behavior on x {
                SmallAnim {}
            }

            // A ring in the card's colour keeps overlapping bubbles apart.
            Rectangle {
                anchors.fill: parent
                anchors.margins: -Look.stroke.ring
                radius: width / 2
                color: "transparent"
                border.width: Look.stroke.ring
                border.color: Look.surfaceColor("normal")
            }
            MediaGlyph {
                anchors.centerIn: parent
                player: bubble.modelData
                size: Look.icon.sm
                color: bubble.contentColor
            }
        }
    }
}
