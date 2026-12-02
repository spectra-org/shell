pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/stats/gameformat.js" as F
import ".."
import "../blocks"

// CPU and RAM: a row each with the last two minutes as a
// sparkline (one sample per 2 s, kept by the daemon) and the value now.
//   cpu, ram:             percent or null
//   cpuHistory, ramHistory: samples, oldest first
//   size:                 slots per sparkline
Card {
    id: root

    property var cpu: null
    property var ram: null
    property var cpuHistory: []
    property var ramHistory: []
    property int size: 60

    level: "normal"
    radius: Look.radiusNormal
    spacing: Look.space.sm

    Repeater {
        model: [["developer_board", "CPU", root.cpu, root.cpuHistory, Theme.tertiary], ["memory_alt", "RAM", root.ram, root.ramHistory, Theme.secondary]]

        RowLayout {
            id: row
            required property var modelData
            Layout.fillWidth: true
            spacing: Look.space.sm

            Icon {
                name: row.modelData[0]
                size: Look.icon.sm
                color: Theme.onSurfaceVariant
            }
            Label {
                Layout.fillWidth: true
                role: "body"
                color: Theme.onSurfaceVariant
                text: row.modelData[1]
            }
            Sparkline {
                values: row.modelData[3]
                size: root.size
                accent: row.modelData[4]
            }
            Label {
                Layout.preferredWidth: Look.gameMeterWidth / 2
                horizontalAlignment: Text.AlignRight
                role: "bodyStrong"
                tabular: true
                text: F.num(row.modelData[2]) + " %"
            }
        }
    }
}
