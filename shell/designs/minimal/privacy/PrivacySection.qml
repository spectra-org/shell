import QtQuick
import "../../../core"
import ".."
import "../blocks"

// A section head in the privacy card: glyph, name, the status pill and,
// for the microphone, the allow switch.
//   glyph, title, status ("used" | "blocked" | "idle")
//   switchable: show the switch; allowed: its state
//   toggled(): the switch asks to flip
Item {
    id: root

    property string glyph: "mic"
    property string title: ""
    property string status: "idle"
    property bool switchable: false
    property bool allowed: true

    signal toggled

    implicitHeight: Look.control.sm

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.sm

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: root.glyph
            filled: true
            size: Look.icon.md
            color: root.status === "blocked" ? Theme.error : root.status === "used" ? Theme.peach : Theme.onSurfaceVariant
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "bodyStrong"
            text: root.title
        }
    }
    Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.sm

        PrivacyStatus {
            anchors.verticalCenter: parent.verticalCenter
            status: root.status
        }
        Switch {
            visible: root.switchable
            anchors.verticalCenter: parent.verticalCenter
            checked: root.allowed
            accessibleName: "Allow " + root.title.toLowerCase()
            onToggled: root.toggled()
        }
    }
}
