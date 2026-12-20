import QtQuick
import "../../../core"
import "../../../modules/displays"
import ".."
import "../blocks"

// "Keep these display settings?" (182 CF1): the countdown as words and a
// line, Go back and Keep. On every monitor at once (KeepPrompt); Enter
// keeps, Esc goes back, no answer goes back (the daemon's timer).
Surface {
    id: root

    readonly property int total: Math.max(1, Displays.trying?.seconds ?? 15)
    readonly property int remaining: Displays.secondsLeft

    implicitWidth: Look.fieldWidth + 2 * Look.control.lg + Look.space.xxl
    implicitHeight: column.implicitHeight + 2 * Look.space.xl
    radius: Look.radiusLarge
    level: "normal"
    floating: true

    Column {
        id: column
        x: Look.space.xl
        y: Look.space.xl
        width: parent.width - 2 * Look.space.xl
        spacing: Look.space.md

        Row {
            width: parent.width
            spacing: Look.space.lg

            Rectangle {
                width: Look.control.lg
                height: width
                radius: width / 2
                color: Theme.primaryContainer

                Icon {
                    anchors.centerIn: parent
                    name: "desktop_windows"
                    size: Look.icon.lg
                    color: Theme.onPrimaryContainer
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Look.control.lg - Look.space.lg
                spacing: Look.space.xs

                Label {
                    width: parent.width
                    role: "headline"
                    text: "Keep these display settings?"
                }
                Label {
                    width: parent.width
                    role: "body"
                    color: Theme.onSurfaceVariant
                    text: "Going back in " + root.remaining + " s. Esc goes back now."
                }
            }
        }
        Rectangle {
            width: parent.width
            height: Look.space.xs
            radius: height / 2
            color: Theme.surfaceContainerHighest

            Rectangle {
                width: parent.width * root.remaining / root.total
                height: parent.height
                radius: parent.radius
                color: Theme.primary

                Behavior on width {
                    NumberAnimation {
                        duration: 1000
                    }
                }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: Look.space.sm

            Button {
                kind: "tonal"
                text: "Go back"
                onClicked: Displays.revert()
            }
            Button {
                icon: "check"
                text: "Keep"
                onClicked: Displays.keep()
            }
        }
    }
}
