import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../../core"
import ".."
import "../blocks"

// The overlay's top row: the game's picture (its desktop icon,
// else a controller glyph on a tint), its name and the session time.
//   name, icon: the game ("" icon = the glyph)
//   time:       "1:42:10" ("" = no session)
//   away:       the game left the screen (the time stands still)
RowLayout {
    id: root

    property string name: ""
    property string icon: ""
    property string time: ""
    property bool away: false

    spacing: Look.space.md

    Rectangle {
        Layout.preferredWidth: Look.gameCover
        Layout.preferredHeight: Look.gameCover
        radius: Look.radiusSmall
        color: Theme.primaryContainer

        IconImage {
            id: pic
            anchors.fill: parent
            anchors.margins: Look.space.xs
            visible: root.icon !== "" && status === Image.Ready
            source: root.icon === "" ? "" : Quickshell.iconPath(root.icon, true)
        }
        Icon {
            anchors.centerIn: parent
            visible: !pic.visible
            name: "sports_esports"
            size: Look.icon.lg
            filled: true
            color: Theme.onPrimaryContainer
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Look.space.xs

        Label {
            Layout.fillWidth: true
            role: "title"
            elide: Text.ElideRight
            text: root.name !== "" ? root.name : "Gaming"
        }
        RowLayout {
            visible: root.time !== ""
            spacing: Look.space.xs

            Icon {
                name: root.away ? "pause_circle" : "timer"
                size: Look.icon.sm
                filled: true
                color: Theme.onSurfaceVariant
            }
            Label {
                role: "bodySmall"
                tabular: true
                color: Theme.onSurfaceVariant
                text: root.time + (root.away ? " · away" : " this session")
            }
        }
    }
}
