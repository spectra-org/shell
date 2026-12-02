pragma ComponentBehavior: Bound

import QtQuick
import ".."
import "../../../core"
import "../../../modules/launcher"
import "../blocks"

// Where the wallpaper mode applies: "Apply to",
// then the kit's chips, All and one per monitor; the target is the accent
// one. ↑ / ↓ switch it (the picker's target keys), a click picks it.
// The keys as a hint at the end when there is room.
//   targets: ["", "DP-1", …] ("" = all monitors)
//   target:  the picked one
Item {
    id: root

    property var targets: LauncherWallpapers.targets
    property string target: LauncherWallpapers.target

    implicitHeight: Look.control.sm

    Row {
        id: chips
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.sm

        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            text: "Apply to"
        }

        Repeater {
            model: root.targets

            Chip {
                id: chip
                required property string modelData

                kind: modelData === root.target ? "accent" : "surface"
                icon: modelData === "" ? "select_all" : "monitor"
                text: modelData === "" ? "All" : modelData
                Accessible.role: Accessible.Button
                Accessible.name: modelData === "" ? "All monitors" : modelData

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: LauncherWallpapers.pick(chip.modelData)
                }
            }
        }
    }

    Label {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: x > chips.width + Look.space.md
        role: "bodySmall"
        color: Theme.outline
        text: "↑ / ↓"
    }
}
