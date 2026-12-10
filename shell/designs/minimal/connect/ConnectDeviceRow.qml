import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/connect/connect.js" as P
import ".."
import "../blocks"

// A device in the menu (CM2): its kind's glyph in a round, the name (a
// primary dot for unread), how it is, the charge; away ones dimmed.
//   device:   the device (ConnectDevice)
//   selected: the row the action strip is for (a hover layer)
//   now:      the time "last seen" counts from (ms)
//   clicked()
ListRow {
    id: root

    property var device: null
    property bool chosen: false
    property real now: Date.now()
    readonly property var charge: P.charge(device)
    readonly property bool away: device?.reachable !== true

    implicitHeight: Look.control.lg
    radius: Look.radiusSmall
    lit: chosen
    Accessible.name: (device?.name ?? "") + ", " + P.status(device, now)

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Look.space.sm
        anchors.rightMargin: Look.space.md
        spacing: Look.space.md
        opacity: root.away ? Look.stateLayer.disabled : 1

        Rectangle {
            implicitWidth: Look.control.sm
            implicitHeight: Look.control.sm
            radius: Look.radiusFull
            color: Theme.surfaceContainerHigh

            Icon {
                anchors.centerIn: parent
                name: P.glyph(root.device)
                size: Look.icon.md
                filled: !root.away
                color: ConnectLook.tone(root.device)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: Look.space.sm

                Label {
                    Layout.fillWidth: (root.device?.unread ?? 0) === 0
                    role: "bodyStrong"
                    elide: Text.ElideRight
                    text: root.device?.name ?? ""
                }
                Rectangle {
                    visible: (root.device?.unread ?? 0) > 0
                    implicitWidth: Look.space.sm
                    implicitHeight: Look.space.sm
                    radius: Look.radiusFull
                    color: Theme.primary
                }
                Item {
                    visible: (root.device?.unread ?? 0) > 0
                    Layout.fillWidth: true
                }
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
            role: "bodyStrong"
            tabular: true
            color: ConnectLook.numberTone(root.device)
            text: root.charge + " %"
        }
    }
}
