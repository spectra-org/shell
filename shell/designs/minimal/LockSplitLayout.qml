pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "blocks"

// The split lock layout: the large clock, the date and the
// password field on the left over the wallpaper; the cards in a
// dashboard drawer joined to the right screen edge (SideDrawer, as the
// history drawer and the docked panel), which slides out with the
// lock-in and back with the unlock. Off the input monitor: the clock and
// date only, no dashboard.
//   entries: the entry names (LockView)
//   input:   this monitor takes the password
//   dashOpen: the dashboard is out
//   (read) mover: what LockMotion moves (the left group)
Item {
    id: root

    property var entries: []
    property bool input: true
    property bool dashOpen: true
    readonly property Item mover: left

    readonly property var leftNames: entries.filter(e => e === "clock" || e === "date" || e === "password")
    readonly property var dashNames: entries.filter(e => e !== "clock" && e !== "date" && e !== "password")

    Column {
        id: left

        // Vertical offset from its place, moved by LockMotion.
        property real rise: 0

        x: Math.round(root.width * Look.lockSplitInset)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.lg
        transform: Translate {
            y: left.rise
        }

        Repeater {
            model: root.leftNames

            LockEntry {
                required property string modelData
                name: modelData
                large: true
            }
        }
    }

    SideDrawer {
        id: dash
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        fullWidth: Look.lockDashWidth
        level: "low"
        shown: root.input && root.dashOpen && root.dashNames.length > 0

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Look.space.xl
            spacing: Look.space.md

            Repeater {
                model: root.input ? root.dashNames : []

                LockEntry {
                    required property string modelData
                    Layout.fillWidth: true
                    name: modelData
                }
            }

            Item {
                Layout.fillHeight: true
            }
        }
    }
}
