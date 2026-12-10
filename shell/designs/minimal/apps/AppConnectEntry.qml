import QtQuick
import "../../../core"
import ".."
import "../blocks"

// An app's bar entry with no account and `[apps.<app>] no_account =
// "connect"`: a pill with the app's glyph and a small add glyph, quieter than
// the live entry; a click opens the app's Add account. Empty (no layout
// space) otherwise.
//   app:  "music" | "calendar" | "home"
//   icon: the glyph (default: the app's)
Item {
    id: root

    required property string app
    property string icon: AppConnectWords.glyph(app)

    readonly property bool empty: !AppAccounts.connects(app)

    implicitHeight: pill.implicitHeight

    Accessible.role: Accessible.Button
    Accessible.name: "Connect " + AppConnectWords.title(app)
    Accessible.onPressAction: AppAccounts.addAccount(root.app)

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: AppAccounts.addAccount(root.app)
    }

    Pill {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        thickness: Look.barPillWidth
        spacing: 0

        Icon {
            name: root.icon
            size: Look.barIconSize
            color: Look.barIconColor
        }
        Icon {
            name: "add"
            size: Look.icon.sm
            color: Look.barIconColor
        }
    }
}
