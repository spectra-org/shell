pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/media"
import "blocks"
import "motion"

// Player chips: one chip per player, the app glyph, its label and
// a playing (graphic_eq) or paused glyph; the shown one filled. A click
// shows that player and pins it. From 4 players the chips show the
// glyphs only (a playing one in the accent) and the hovered one grows to
// show its name. Set `width`.
//   players: all players
//   player:  the shown one
Item {
    id: root

    property var players: []
    property var player: null

    readonly property int count: players.length
    readonly property bool compact: count >= 4
    readonly property real gap: Look.mediaChipGap
    readonly property real share: count > 0 ? (width - (count - 1) * gap) / count : 0
    // The hovered chip (compact only) and the width it asks for.
    property int hoverIndex: -1
    property real hoverWant: 0
    readonly property real minChip: Look.control.sm
    readonly property real hoverWidth: Math.max(share, Math.min(hoverWant, width - (count - 1) * (gap + minChip)))

    function chipWidth(i: int): real {
        if (!compact || hoverIndex < 0 || hoverIndex >= count)
            return share;
        if (i === hoverIndex)
            return hoverWidth;
        return (width - (count - 1) * gap - hoverWidth) / (count - 1);
    }

    implicitHeight: Look.control.sm

    Row {
        spacing: root.gap

        Repeater {
            model: root.players

            ButtonBase {
                id: chip

                required property var modelData
                required property int index

                readonly property bool on: modelData === root.player
                readonly property bool named: !root.compact || hovered
                readonly property string label: Media.labelOf(modelData, root.players, true)
                // Padding, the two glyphs and their gaps.
                readonly property real chrome: 2 * Look.space.sm + 2 * Look.icon.sm + 2 * Look.space.xs

                width: root.chipWidth(index)
                height: Look.control.sm
                fill: on ? Theme.primary : Look.surfaceColor("high")
                contentColor: on ? Theme.onPrimary : Theme.onSurface
                Accessible.name: label + (modelData?.isPlaying ? ", playing" : ", paused")
                onClicked: Media.pin(modelData)
                onHoveredChanged: {
                    if (hovered) {
                        root.hoverWant = chrome + name.implicitWidth;
                        root.hoverIndex = index;
                    } else if (root.hoverIndex === index) {
                        root.hoverIndex = -1;
                    }
                }
                Behavior on width {
                    SmallAnim {}
                }

                Row {
                    anchors.centerIn: parent
                    spacing: Look.space.xs

                    MediaGlyph {
                        anchors.verticalCenter: parent.verticalCenter
                        player: chip.modelData
                        size: Look.icon.sm
                        filled: true
                        color: chip.on ? Theme.onPrimary : root.compact && (chip.modelData?.isPlaying ?? false) ? Theme.primary : Theme.onSurfaceVariant
                    }
                    Label {
                        id: name
                        anchors.verticalCenter: parent.verticalCenter
                        visible: chip.named && width > 0
                        width: Math.max(0, Math.min(implicitWidth, chip.width - chip.chrome))
                        role: "label"
                        color: chip.contentColor
                        elide: Text.ElideRight
                        text: chip.label
                    }
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !root.compact || chip.named
                        name: chip.modelData?.isPlaying ? "graphic_eq" : "pause"
                        size: Look.icon.sm
                        filled: true
                        color: chip.on ? Theme.onPrimary : Theme.primary
                    }
                }
            }
        }
    }
}
