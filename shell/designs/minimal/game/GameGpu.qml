pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/stats/gameformat.js" as F
import ".."
import "../blocks"

// The GPU card: load in the header, then temperature, clock,
// power and VRAM, each a row with a meter. Unknown values show "--" and an
// empty meter (NVIDIA has none of them in sysfs).
//   load:   percent or null
//   detail: {temp_c, clock_mhz, power_w, vram_used_gb, vram_total_gb} or null
Card {
    id: root

    property var load: null
    property var detail: null

    level: "normal"
    radius: Look.radiusNormal
    spacing: Look.space.sm

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.xs

        Icon {
            name: "memory"
            size: Look.icon.sm
            color: Theme.onSurfaceVariant
        }
        Label {
            Layout.fillWidth: true
            role: "label"
            color: Theme.onSurfaceVariant
            text: "GPU"
        }
        Label {
            role: "label"
            tabular: true
            text: F.num(root.load) + " %"
        }
    }

    Repeater {
        // [glyph, name, value text, 0..1 or null, hot]
        model: {
            const d = root.detail ?? {};
            const t = d.temp_c ?? null;
            return [["device_thermostat", "Temperature", F.num(t) + " °C", F.frac(t === null ? null : t - 30, 70), t !== null && t >= 85], ["speed", "Clock", d.clock_mhz === null || d.clock_mhz === undefined ? "--" : (d.clock_mhz / 1000).toFixed(2) + " GHz", F.frac(d.clock_mhz, 3000), false], ["bolt", "Power", F.num(d.power_w) + " W", F.frac(d.power_w, 350), false], ["sd_card", "VRAM", F.vram(d.vram_used_gb, d.vram_total_gb), F.frac(d.vram_used_gb, d.vram_total_gb), false]];
        }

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
            Rectangle {
                Layout.preferredWidth: Look.gameMeterWidth
                Layout.preferredHeight: Look.gameMeterHeight
                radius: height / 2
                color: Look.surfaceColor("highest")

                Rectangle {
                    width: parent.width * (row.modelData[3] ?? 0)
                    height: parent.height
                    radius: height / 2
                    color: row.modelData[4] ? Theme.error : row.modelData[0] === "device_thermostat" ? Theme.tertiary : Theme.primary
                }
            }
            Label {
                Layout.preferredWidth: Look.gameMeterWidth
                horizontalAlignment: Text.AlignRight
                role: "bodyStrong"
                tabular: true
                text: row.modelData[2]
            }
        }
    }
}
