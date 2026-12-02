pragma ComponentBehavior: Bound

import Quickshell.Widgets
import QtQuick
import ".."
import "../../../core"
import "../../../modules/wallpaper"
import "../blocks"

// One wallpaper set drawn as the desk (WSET1): its pictures side by side at
// the monitors' proportions, left to right, each with its role; a palette
// mark on the pictures that drive the colours; under them the name, a note
// and the colour source (a lock for a set declared in the config).
//   set:        {name, config, placed: {screen: path}, seed}
//   screens:    [{name, width, height}] left to right
//   tileHeight: the pictures' height
//   note:       quiet text after the name ("" = none)
//   roles:      a role pill on every picture
Item {
    id: card

    property var set: null
    property var screens: WallpaperSets.screens
    property var thumbs: Wallpaper.thumbs
    property int tileHeight: 124
    property string note: ""
    property bool roles: true

    readonly property var placed: set?.placed ?? {}
    readonly property var seed: set?.seed ?? null
    readonly property int pad: Look.space.sm + Look.space.xs

    implicitWidth: map.implicitWidth + 2 * pad
    implicitHeight: pad + tileHeight + Look.space.sm + Look.control.sm + Look.space.xs

    function marked(screen: string): bool {
        return seed === "all" || (seed !== null && (seed === screen || seed === WallpaperSets.roleOf(screen)));
    }

    function roleText(screen: string): string {
        const r = WallpaperSets.roleOf(screen);
        return r === screen ? screen : WallpaperSets.seedLabel(r, card.screens.length);
    }

    Rectangle {
        anchors.fill: parent
        radius: Look.radiusInside(Look.radiusLarge)
        color: Theme.surface
    }

    Row {
        id: map
        x: card.pad
        y: card.pad
        spacing: Look.space.xs

        Repeater {
            model: card.screens

            ClippingRectangle {
                id: tile
                required property var modelData
                readonly property var path: card.placed[modelData.name] ?? null
                readonly property var thumb: path === null ? undefined : card.thumbs[path]

                width: Math.round(card.tileHeight * modelData.width / Math.max(1, modelData.height))
                height: card.tileHeight
                radius: Look.radiusSmall
                color: tile.path === null ? Theme.surfaceContainerLow : Theme.surfaceContainerHigh

                Image {
                    visible: tile.path !== null
                    anchors.fill: parent
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: Look.pickerThumbWidth
                    sourceSize.height: Look.pickerThumbHeight
                    source: tile.path === null ? "" : Wallpaper.fileUrl(tile.thumb === undefined ? tile.path : tile.thumb)
                }

                Label {
                    visible: tile.path === null
                    anchors.centerIn: parent
                    role: "caption"
                    color: Theme.onSurfaceVariant
                    text: "keeps its own"
                }

                // The role pill, with the palette mark when this picture
                // drives the colours.
                Rectangle {
                    visible: card.roles || card.marked(tile.modelData.name)
                    x: Look.space.xs + Look.space.xs
                    y: parent.height - height - Look.space.xs - Look.space.xs
                    height: Look.icon.md
                    width: pill.implicitWidth + 2 * Look.space.sm
                    radius: Look.radiusFull
                    color: Theme.surfaceContainerHighest
                    opacity: 0.92

                    Row {
                        id: pill
                        anchors.centerIn: parent
                        spacing: Look.space.xs
                        Icon {
                            visible: card.marked(tile.modelData.name)
                            anchors.verticalCenter: parent.verticalCenter
                            name: "palette"
                            size: Look.icon.sm
                            filled: true
                            color: Theme.primary
                        }
                        Label {
                            visible: card.roles
                            anchors.verticalCenter: parent.verticalCenter
                            role: "caption"
                            color: Theme.onSurface
                            text: card.roleText(tile.modelData.name)
                        }
                    }
                }
            }
        }
    }

    Item {
        x: card.pad
        y: map.y + map.height + Look.space.sm
        width: card.width - 2 * card.pad
        height: Look.control.sm

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.sm
            Label {
                role: "body"
                color: Theme.onSurface
                text: card.set?.name ?? ""
            }
            Label {
                visible: card.note !== ""
                anchors.baseline: parent.children[0].baseline
                role: "caption"
                color: Theme.outline
                text: card.note
            }
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.xs
            Chip {
                visible: card.set?.config === true
                icon: "lock"
                text: "config"
                kind: "outline"
            }
            Chip {
                icon: "palette"
                text: WallpaperSets.seedLabel(card.seed, card.screens.length)
                kind: "surface"
            }
        }
    }
}
