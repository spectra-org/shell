import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/bluetooth"
import "../blocks"

// One Bluetooth device in the popout (BT1). Paired: its glyph (primary
// while connected), the name, the battery, and disconnect / connect (or
// "Connecting…" with a cancel); a click on the row opens it like a saved
// network: Forget, Connect or Disconnect. New: dimmed, with "Pair".
//   device: {path, name, icon, connected, connecting, battery, named}
//   paired, open; hideNames: the name reads "Hidden while sharing"
//   picked(): the row was clicked; act(what): "connect" | "disconnect" |
//   "forget" | "pair"
Item {
    id: root

    property var device: ({})
    property bool paired: true
    property bool open: false
    property bool hideNames: false
    signal picked
    signal act(string what)

    readonly property bool on: device.connected ?? false
    readonly property bool busy: device.connecting ?? false

    implicitHeight: open ? card.implicitHeight : Look.control.sm

    Rectangle {
        visible: !root.open
        anchors.fill: parent
        radius: Look.radiusSmall
        color: root.busy ? Qt.alpha(Theme.onSurface, Look.stateLayer.hover) : area.containsMouse && root.paired ? Qt.alpha(Theme.onSurface, Look.stateLayer.hover) : "transparent"

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            enabled: root.paired
            cursorShape: Qt.PointingHandCursor
            onClicked: root.picked()
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Look.space.sm
            anchors.rightMargin: Look.space.xs
            spacing: Look.space.md

            Icon {
                name: Bt.glyph(root.device.icon ?? "")
                size: Look.icon.md
                filled: true
                color: root.on ? Theme.primary : root.paired ? Theme.onSurfaceVariant : Theme.outline
            }
            Label {
                Layout.fillWidth: true
                role: root.on ? "bodyStrong" : "body"
                color: root.paired ? Theme.onSurface : Theme.onSurfaceVariant
                elide: Text.ElideRight
                text: !(root.device.named ?? true) ? "Unnamed device" : root.hideNames ? "Hidden while sharing" : root.device.name
            }
            Row {
                visible: root.paired && !root.busy && (root.device.battery ?? -1) >= 0
                spacing: Look.space.xs
                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: (root.device.battery ?? 0) >= 60 ? "battery_5_bar" : (root.device.battery ?? 0) >= 30 ? "battery_3_bar" : "battery_1_bar"
                    size: Look.icon.sm
                    filled: true
                    color: Theme.onSurfaceVariant
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "caption"
                    tabular: true
                    color: Theme.onSurfaceVariant
                    text: (root.device.battery ?? 0) + " %"
                }
            }
            Label {
                id: connecting
                visible: root.busy
                role: "caption"
                color: Theme.onSurfaceVariant
                text: "Connecting…"
                SequentialAnimation on opacity {
                    running: connecting.visible
                    loops: Animation.Infinite
                    onRunningChanged: if (!running)
                        connecting.opacity = 1
                    NumberAnimation {
                        to: 0.35
                        duration: 600
                    }
                    NumberAnimation {
                        to: 1
                        duration: 600
                    }
                }
            }
            IconButton {
                visible: root.paired
                kind: root.on || root.busy ? "tonal" : "plain"
                size: "sm"
                icon: root.busy ? "close" : root.on ? "link_off" : "link"
                accessibleName: root.busy ? "Cancel" : root.on ? "Disconnect" : "Connect"
                onClicked: root.act(root.on || root.busy ? "disconnect" : "connect")
            }
            Button {
                visible: !root.paired
                kind: "tonal"
                size: "sm"
                text: "Pair"
                onClicked: root.act("pair")
            }
        }
    }

    Rectangle {
        id: card
        visible: root.open
        width: parent.width
        implicitHeight: body.implicitHeight + 2 * Look.space.sm
        radius: Look.radiusSmall
        color: Theme.surfaceContainerHigh

        ColumnLayout {
            id: body
            x: Look.space.sm
            y: Look.space.sm
            width: parent.width - 2 * Look.space.sm
            spacing: Look.space.sm

            RowLayout {
                Layout.fillWidth: true
                spacing: Look.space.md
                Icon {
                    name: Bt.glyph(root.device.icon ?? "")
                    size: Look.icon.md
                    filled: true
                    color: root.on ? Theme.primary : Theme.onSurface
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label {
                        Layout.fillWidth: true
                        role: "bodyStrong"
                        elide: Text.ElideRight
                        text: root.hideNames ? "Hidden while sharing" : root.device.name ?? ""
                    }
                    Label {
                        role: "caption"
                        color: Theme.onSurfaceVariant
                        text: (root.on ? "Connected" : "Paired") + ((root.device.battery ?? -1) >= 0 ? " · " + root.device.battery + " %" : "")
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: Look.space.sm
                Button {
                    kind: "tonal"
                    size: "sm"
                    icon: "delete"
                    text: "Forget"
                    onClicked: root.act("forget")
                }
                Item {
                    Layout.fillWidth: true
                }
                Button {
                    kind: "filled"
                    size: "sm"
                    text: root.on ? "Disconnect" : "Connect"
                    onClicked: root.act(root.on ? "disconnect" : "connect")
                }
            }
        }
    }
}
