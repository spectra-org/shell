import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../blocks"
import "../../../modules/connect/connect.js" as P

// One device on the lock's Devices card (LD3): its glyph, name,
// "charging" and percent, a thin level bar under the name. Away: dimmed,
// "away · 58 % 2 h ago" and no bar. Tones from BatteryTone.
//   device: a LockBatteries entry {glyph, chargeGlyph, name, level, charging, away, seen}
//   now:    the time "ago" counts from (ms)
ColumnLayout {
    id: row

    required property var device
    property real now: Date.now()
    readonly property bool away: device?.away === true

    // "away · 58 % 2 h ago" (no "ago" when it was never seen).
    function awayText(): string {
        const a = P.ago(device.seen, now);
        return "away · " + Math.round(device.level * 100) + " %" + (a ? " " + a : "");
    }

    spacing: Look.space.xs
    opacity: away ? 0.5 : 1

    BatteryTone {
        id: tone
        info: ({
                percent: Math.round((row.device?.level ?? 0) * 100),
                charge: row.device?.charging ? "charging" : "discharging",
                on_battery: true
            })
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.sm

        Icon {
            id: glyph
            name: row.away ? row.device.glyph : row.device.chargeGlyph
            size: Look.icon.md
            color: row.away ? Theme.onSurfaceVariant : tone.icon
        }
        Label {
            Layout.fillWidth: true
            role: "body"
            elide: Text.ElideRight
            text: row.device?.name ?? ""
        }
        Label {
            visible: !row.away && row.device.charging
            role: "bodySmall"
            color: Theme.primary
            text: "charging"
        }
        Label {
            visible: !row.away
            Layout.minimumWidth: Look.space.xxl
            horizontalAlignment: Text.AlignRight
            role: "bodyStrong"
            tabular: true
            color: tone.number
            text: Math.round((row.device?.level ?? 0) * 100) + " %"
        }
        Label {
            visible: row.away
            role: "bodySmall"
            tabular: true
            color: Theme.onSurfaceVariant
            text: row.away ? row.awayText() : ""
        }
    }
    // The level, under the name.
    Rectangle {
        visible: !row.away
        Layout.fillWidth: true
        Layout.leftMargin: glyph.size + Look.space.sm
        implicitHeight: 3
        radius: Look.radiusFull
        color: Theme.surfaceContainerHighest

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, row.device?.level ?? 0))
            height: parent.height
            radius: Look.radiusFull
            color: tone.fill
        }
    }
}
