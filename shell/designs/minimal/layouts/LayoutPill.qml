import QtQuick
import ".."
import "../../../core"
import "../blocks"
import "../motion"

// The dock pill (166 DK2): "Docked: layout '<name>' restored", a monitor
// glyph in primary, on the surface colour. Slides down and fades in when
// `shown`, back up when it goes (notification motion).
//   shown: on screen
//   name:  the restored layout's name
Item {
    id: root

    property bool shown: false
    property string name: ""

    implicitWidth: pill.width
    implicitHeight: pill.height + Look.space.lg
    // 0 hidden .. 1 shown; the window stays mapped until it is back at 0.
    property real progress: shown ? 1 : 0
    Behavior on progress {
        EnterAnim {}
    }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: Look.space.lg * root.progress
        opacity: root.progress
        height: Look.control.sm
        width: row.implicitWidth + Look.space.md + Look.space.lg
        radius: Look.radiusFull
        color: Look.surfaceColor("normal")
        border.width: Look.surfaceBorder
        border.color: Look.surfaceBorderColor

        Row {
            id: row
            x: Look.space.md
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "desktop_windows"
                size: Look.icon.md
                color: Theme.primary
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "body"
                text: "Docked: layout '" + root.name + "' restored"
            }
        }
    }
}
