pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/fingerprint"
import "../../../modules/fingerprint/names.js" as Names
import ".."
import "../blocks"

// FH1, the first page: one row per enrolled finger (its name and when
// Spectra added it), a delete button on the hovered or selected row, the
// "Add a finger" button; no fingers: a big glyph and why. A reader that
// filled up or went away says so above the button.
//   current: the selected row (-1: none; keys move it)
//   remove(finger), add(): asked of the view (confirm, menu)
ColumnLayout {
    id: root

    property int current: -1

    signal remove(string finger)
    signal add

    readonly property var fingers: Fingerprint.fingers
    readonly property string error: Fingerprint.error

    spacing: Look.space.xs

    Label {
        visible: root.fingers.length > 0
        Layout.leftMargin: Look.space.md
        Layout.topMargin: Look.space.sm
        role: "label"
        color: Theme.onSurfaceVariant
        text: root.fingers.length === 1 ? "1 finger" : root.fingers.length + " fingers"
    }
    Repeater {
        model: root.fingers

        ListRow {
            id: row
            required property var modelData
            required property int index

            Layout.fillWidth: true
            implicitHeight: FingerprintLook.row
            radius: Look.radiusNormal
            lit: root.current === index
            onClicked: root.current = index
            Accessible.name: Names.finger(modelData.finger)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Look.space.md
                anchors.rightMargin: Look.space.sm
                spacing: Look.space.md

                Rectangle {
                    implicitWidth: FingerprintLook.rowTile
                    implicitHeight: FingerprintLook.rowTile
                    radius: Look.radiusSmall
                    color: Theme.surfaceContainerHighest

                    Icon {
                        anchors.centerIn: parent
                        name: "fingerprint"
                        size: Look.icon.lg
                        color: Theme.primary
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        role: "bodyStrong"
                        text: Names.finger(row.modelData.finger)
                    }
                    Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        role: "bodySmall"
                        color: Theme.outline
                        text: Names.added(row.modelData.added) || "Added with another tool"
                    }
                }
                IconButton {
                    visible: row.hovered || row.lit
                    icon: "delete"
                    kind: "plain"
                    size: "sm"
                    contentColor: Theme.error
                    accessibleName: "Remove " + Names.finger(row.modelData.finger)
                    onClicked: root.remove(row.modelData.finger)
                }
            }
        }
    }
    FingerprintNotice {
        visible: root.fingers.length === 0
        Layout.fillWidth: true
        Layout.fillHeight: true
        icon: "fingerprint"
        title: "No fingers yet"
        text: "Add one to unlock the lock screen, and the vault after its first unlock, with your finger."
    }
    Item {
        visible: root.fingers.length > 0
        Layout.fillHeight: true
    }
    Row {
        visible: root.error === "data-full" || root.error === "disconnected"
        Layout.alignment: Qt.AlignHCenter
        spacing: Look.space.xs

        Icon {
            name: "error"
            size: Look.icon.sm
            color: Theme.error
        }
        Label {
            color: Theme.error
            text: root.error === "data-full" ? "The reader is full. Remove a finger first." : "The reader was disconnected."
        }
    }
    Button {
        Layout.fillWidth: true
        Layout.topMargin: Look.space.sm
        icon: "add"
        text: "Add a finger"
        enabled: !Fingerprint.working && Fingerprint.added.length < Names.FINGERS.length
        onClicked: root.add()
    }
}
