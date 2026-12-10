import QtQuick
import "../../../core"
import ".."
import "../blocks"

// The quiet "Connect" card of an app with no account
// (`[apps.<app>] no_account = "connect"`): the app's glyph and name, "No
// account yet" and a tonal Connect button; a click anywhere opens the app's
// Add account. Shown only while AppAccounts says so.
//   app: "music" | "calendar" | "home"
Surface {
    id: root

    required property string app

    visible: AppAccounts.connects(app)
    width: row.implicitWidth + 2 * Look.padding
    height: row.implicitHeight + 2 * Look.padding
    radius: Look.radiusLarge
    level: "normal"
    floating: true

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: AppAccounts.addAccount(root.app)
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Look.spacing

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: AppConnectWords.glyph(root.app)
            size: Look.icon.lg
            color: Theme.onSurfaceVariant
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter

            Label {
                role: "bodyStrong"
                text: AppConnectWords.title(root.app)
            }
            Label {
                role: "bodySmall"
                color: Theme.onSurfaceVariant
                text: "No account yet"
            }
        }
        Button {
            anchors.verticalCenter: parent.verticalCenter
            kind: "tonal"
            size: "sm"
            text: "Connect"
            onClicked: AppAccounts.addAccount(root.app)
        }
    }
}
