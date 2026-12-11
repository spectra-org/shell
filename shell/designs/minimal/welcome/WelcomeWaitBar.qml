import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"

// What the welcome shrinks to while a step's own window is out: one
// small pill, "Waiting for <step>…" and a way back. The welcome comes
// back by itself once the step is done or its window closes.
Surface {
    id: root

    implicitWidth: row.implicitWidth + 2 * Look.space.md
    implicitHeight: Look.control.md + 2 * Look.space.xs
    radius: height / 2
    level: "high"
    floating: true

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Look.space.md

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: Welcome.promptOut ? "admin_panel_settings" : Welcome.words(Welcome.current).icon
            size: Look.icon.md
            color: Theme.primary
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "body"
            text: Welcome.promptOut ? "Approve in the prompt, then the welcome comes back" : "Waiting for " + Welcome.waitFor(Welcome.current) + "… finish it in its window"
        }
        Button {
            anchors.verticalCenter: parent.verticalCenter
            visible: !Welcome.promptOut
            kind: "tonal"
            size: "sm"
            text: "Back to the welcome"
            onClicked: Welcome.backToWelcome()
        }
    }
}
