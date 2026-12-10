import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/connect/connect.js" as P
import ".."
import "../blocks"

// The popout's head (PP1): the phone's glyph in a round, its name, how it
// is (reachable, charging, unreachable · last seen), the charge large, and
// under it the level line.
//   device: the phone (ConnectDevice)
//   now:    the time "last seen" counts from (ms)
ColumnLayout {
    id: root

    property var device: null
    property real now: Date.now()
    readonly property var charge: P.charge(device)

    spacing: Look.space.md

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.md

        Rectangle {
            implicitWidth: Look.control.md
            implicitHeight: Look.control.md
            radius: Look.radiusFull
            color: root.device?.reachable ? Theme.primaryContainer : Theme.surfaceContainerHigh

            Icon {
                anchors.centerIn: parent
                name: ConnectLook.glyph(root.device)
                size: Look.icon.lg
                filled: true
                color: root.device?.reachable ? Theme.onPrimaryContainer : Theme.outline
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Label {
                Layout.fillWidth: true
                role: "title"
                elide: Text.ElideRight
                text: root.device?.name ?? ""
            }
            Label {
                Layout.fillWidth: true
                role: "bodySmall"
                color: Theme.onSurfaceVariant
                elide: Text.ElideRight
                text: P.status(root.device, root.now)
            }
        }

        Label {
            visible: root.charge !== null
            role: "headlineLarge"
            tabular: true
            color: ConnectLook.numberTone(root.device)
            text: root.charge + " %"
        }
    }

    // The level line.
    Rectangle {
        visible: root.charge !== null
        Layout.fillWidth: true
        implicitHeight: Look.space.sm
        radius: Look.radiusFull
        color: Theme.surfaceContainerHigh

        Rectangle {
            width: parent.width * Math.max(0, Math.min(100, root.charge ?? 0)) / 100
            height: parent.height
            radius: Look.radiusFull
            color: ConnectLook.tone(root.device)
        }
    }
}
