pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/power"
import "../blocks"

// The lock's battery entry as a Devices card like weather and media
// (LD3, `[lock.battery] look = "devices"`, the default): the laptop as the
// hero (its percent in display type, "This laptop" and time left, its
// battery glyph over a soft light in primary, peach when low), a hairline,
// then a row per other battery (BatteryDeviceRow; away ones dimmed with
// their last charge).
//   model: LockBatteries
//   now:   the time "2 h ago" counts from (ms)
LockCard {
    id: card

    required property LockBatteries model
    property real now: Date.now()
    readonly property var laptop: model.laptop
    readonly property point glow: {
        heroGlyph.x;
        heroGlyph.y;
        card.width;
        card.height;
        return heroGlyph.mapToItem(card, heroGlyph.width / 2, heroGlyph.height / 2);
    }

    icon: "devices"
    label: "Devices"

    BatteryTone {
        id: tone
        info: card.model.laptopInfo
    }

    backdrop: BatteryGlow {
        visible: card.laptop !== null
        anchors.fill: parent
        color: tone.level !== "normal" ? tone.warn : Theme.primary
        glowX: card.glow.x
        glowY: card.glow.y
    }

    // The laptop: the percent, its name and time left, the glyph.
    RowLayout {
        visible: card.laptop !== null
        Layout.fillWidth: true
        spacing: Look.space.md

        Label {
            role: "display"
            tabular: true
            color: tone.number
            text: (card.model.laptopInfo?.percent ?? "") + " %"
        }
        Column {
            Layout.fillWidth: true
            spacing: 0
            Row {
                width: parent.width
                Label {
                    role: "body"
                    text: "This laptop"
                }
                Label {
                    visible: tone.level !== "normal"
                    role: "body"
                    color: tone.warn
                    text: " · low"
                }
            }
            Label {
                visible: text !== ""
                width: parent.width
                elide: Text.ElideRight
                role: "bodySmall"
                tabular: true
                color: Theme.onSurfaceVariant
                text: card.laptop ? card.model.timeText(card.laptop) : ""
            }
        }
        Icon {
            id: heroGlyph
            name: Battery.glyphOf(card.model.laptopInfo)
            size: Look.icon.xl
            filled: true
            rotation: 90
            color: tone.icon
        }
    }
    Rectangle {
        visible: card.laptop !== null && card.model.others.length > 0
        Layout.fillWidth: true
        implicitHeight: Look.stroke.hairline
        color: Theme.surfaceContainerHighest
    }
    Repeater {
        model: card.model.others

        BatteryDeviceRow {
            required property var modelData
            Layout.fillWidth: true
            device: modelData
            now: card.now
        }
    }
}
