pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "../../core"
import "blocks"

// MP2 (120): a desktop widget's "Show on" map, over its card (floating or
// a dock section). The monitors drawn to scale where they sit; a click
// moves the widget there and the daemon remembers it (by serial or
// description, so a cable swap keeps it); "Default" goes back to the
// widget's `monitor` key. The host opens it on a right click (`toggle()`).
//   group:      the widget ("media", "weather", "calendar", "music")
//   screenName: the screen the card is on
//   radius:     the card's corner radius
//   screens:    the monitors (default: Quickshell.screens; the gallery
//               passes fakes: {name, model, x, y, width, height})
//   (read) open
//   (read) menuOn: `[monitors] widget_menu`; hosts leave the right click
//               alone while false
Item {
    id: root

    property string group: ""
    property string screenName: ""
    property real radius: Look.radiusLarge
    property var screens: Quickshell.screens
    property bool open: false

    readonly property bool menuOn: Daemon.state?.roles?.widget_menu === true
    onMenuOnChanged: if (!menuOn)
        open = false

    readonly property var picked: Daemon.state?.roles?.widgets ?? ({})
    readonly property bool saved: picked[group] !== undefined
    readonly property string current: picked[group] ?? screenName

    function toggle(): void {
        open = !open;
    }

    function pick(name: var): void {
        Daemon.send({
            type: "widget_monitor",
            widget: root.group,
            monitor: name
        });
        open = false;
    }

    visible: open
    z: 10

    // Made only while open: a widget window carries it for its whole life.
    Loader {
        anchors.fill: parent
        active: root.open
        sourceComponent: Item {
            // Takes every click while open; a right click closes it.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                hoverEnabled: true
                onClicked: e => {
                    if (e.button === Qt.RightButton)
                        root.open = false;
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: root.radius
                color: Look.surfaceColor("high")
            }

            Label {
                id: title
                x: Look.padding
                anchors.verticalCenter: close.verticalCenter
                role: "label"
                color: Theme.onSurfaceVariant
                text: "Show on"
            }

            IconButton {
                id: close
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Look.space.xs
                icon: "close"
                kind: "plain"
                size: "sm"
                onClicked: root.open = false
            }

            Chip {
                id: reset
                anchors.right: close.left
                anchors.rightMargin: Look.space.xs
                anchors.verticalCenter: close.verticalCenter
                icon: "restart_alt"
                text: "Default"
                kind: "outline"
                opacity: root.saved ? 1 : 0.5
                MouseArea {
                    anchors.fill: parent
                    enabled: root.saved
                    cursorShape: root.saved ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.pick(null)
                }
            }

            // The layout, scaled to fit under the header.
            Item {
                id: map
                x: Look.padding
                y: close.y + close.height + Look.space.xs
                width: parent.width - 2 * Look.padding
                height: parent.height - y - Look.space.sm

                readonly property var list: Array.from(root.screens ?? [])
                readonly property real minX: Math.min(...list.map(s => s.x))
                readonly property real minY: Math.min(...list.map(s => s.y))
                readonly property real spanW: Math.max(1, Math.max(...list.map(s => s.x + s.width)) - minX)
                readonly property real spanH: Math.max(1, Math.max(...list.map(s => s.y + s.height)) - minY)
                readonly property real k: Math.min(width / spanW, height / spanH)
                // Centered in the space.
                readonly property real offX: (width - spanW * k) / 2
                readonly property real offY: (height - spanH * k) / 2

                Repeater {
                    model: map.list

                    Rectangle {
                        id: mon
                        required property var modelData
                        readonly property bool isCurrent: modelData.name === root.current
                        // A gap between neighbours.
                        readonly property real gap: Look.space.xs / 2

                        x: map.offX + (modelData.x - map.minX) * map.k + gap
                        y: map.offY + (modelData.y - map.minY) * map.k + gap
                        width: modelData.width * map.k - 2 * gap
                        height: modelData.height * map.k - 2 * gap
                        radius: Look.radiusSmall
                        color: isCurrent ? Theme.primaryContainer : hover.hovered ? Theme.secondaryContainer : Look.surfaceColor("highest")
                        border.width: isCurrent ? Look.stroke.ring : 0
                        border.color: Theme.primary

                        HoverHandler {
                            id: hover
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: root.pick(mon.modelData.name)
                        }

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 2 * Look.space.xs
                            Label {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                role: "label"
                                elide: Text.ElideRight
                                color: mon.isCurrent ? Theme.onPrimaryContainer : Theme.onSurface
                                text: mon.modelData.model || mon.modelData.name
                            }
                            Label {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                role: "caption"
                                elide: Text.ElideRight
                                color: mon.isCurrent ? Theme.onPrimaryContainer : Theme.onSurfaceVariant
                                text: mon.modelData.name
                            }
                        }
                    }
                }
            }
        }
    }
}
