pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../blocks"
import ".."

// Details: what Quickshell passes on (the action, the identity, PAM's
// prompt, the icon), and a note that who asked is not known: Quickshell
// 0.3.2 drops polkit's details (subject and caller PIDs, pkexec's command).
//   rows: [[key, value, mono]]
Rectangle {
    id: root

    property var rows: []

    width: parent?.width ?? 0
    height: grid.height + 2 * Look.space.md
    radius: Look.radiusNormal
    color: Theme.surface

    Column {
        id: grid
        x: Look.space.lg
        y: Look.space.md
        width: root.width - 2 * Look.space.lg
        spacing: Look.space.xs + Look.space.xs / 2

        Repeater {
            model: root.rows

            Row {
                id: line
                required property var modelData
                width: grid.width
                spacing: Look.space.md

                Label {
                    id: key
                    width: Look.control.lg + Look.space.xl
                    role: "label"
                    color: Theme.outline
                    text: line.modelData[0]
                }
                Label {
                    width: line.width - key.width - line.spacing
                    role: "label"
                    font.family: line.modelData[2] ? PolkitLook.mono : Look.fontFamily
                    wrapMode: Text.WrapAnywhere
                    text: line.modelData[1]
                }
            }
        }
        Row {
            width: grid.width
            spacing: Look.space.xs

            Icon {
                id: info
                name: "info"
                size: Look.icon.sm - Look.space.xs / 2
                color: Theme.yellow
            }
            Label {
                width: grid.width - info.width - Look.space.xs
                role: "caption"
                color: Theme.yellow
                wrapMode: Text.Wrap
                text: "Who asked (program, PID, command line) is not shown: Quickshell does not pass polkit's details on yet."
            }
        }
    }
}
