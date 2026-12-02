import QtQuick
import "../../../core"
import "../blocks"
import ".."

// The share picker sheet's foot (123, SP1): a hairline, the restore switch
// with what it means, Cancel and Share; the keys under it.
//   restore, target (words for "the app may share <target> again"),
//   shareText, shareTexts (every label it may show: its width is the widest), canShare
//   restoreToggled(), shared(), cancelled()
Column {
    id: root

    property bool restore: false
    property string target: ""
    property string shareText: "Share"
    property var shareTexts: []
    property bool canShare: true

    signal restoreToggled
    signal shared
    signal cancelled

    spacing: Look.space.md

    Rectangle {
        width: parent.width
        height: Look.stroke.hairline
        color: Theme.surfaceContainerHigh
    }

    Item {
        width: parent.width
        height: Look.control.md

        // Measures the widest Share label (drawn at opacity 0, takes no input).
        Column {
            id: widest
            opacity: 0
            enabled: false
            Repeater {
                model: root.shareTexts
                Button {
                    required property string modelData
                    icon: "screen_share"
                    text: modelData
                }
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.md

            Switch {
                anchors.verticalCenter: parent.verticalCenter
                checked: root.restore
                accessibleName: "Allow restore"
                onToggled: root.restoreToggled()
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Label {
                    role: "body"
                    text: "Allow restore"
                }
                Label {
                    role: "caption"
                    color: Theme.onSurfaceVariant
                    text: root.restore ? "The app may share " + root.target + " again without asking" : "The app asks again next time"
                }
            }
        }

        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.sm

            Button {
                kind: "tonal"
                text: "Cancel"
                onClicked: root.cancelled()
            }
            Button {
                width: Math.max(implicitWidth, widest.implicitWidth)
                icon: "screen_share"
                text: root.shareText
                enabled: root.canShare
                onClicked: root.shared()
            }
        }
    }

    Row {
        spacing: Look.space.lg
        KeyHint {
            key: "1-4"
            text: "section"
        }
        KeyHint {
            key: "← → ↑ ↓"
            text: "move"
        }
        KeyHint {
            key: "Space"
            text: "restore"
        }
        KeyHint {
            key: "↵"
            text: "share"
        }
        KeyHint {
            key: "Esc"
            text: "cancel"
        }
    }
}
