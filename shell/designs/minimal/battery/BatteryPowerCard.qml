pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/power"
import "../blocks"

// The lock's battery entry as one Power card (LD1, `[lock.battery] look =
// "power"`): the laptop as the hero (its percent, time left, the stepped
// battery glyph, a level bar), then every other battery as a ring, four
// to a row (away ones dashed with "away").
//   model: LockBatteries
LockCard {
    id: card

    required property LockBatteries model
    readonly property var laptop: model.laptop

    icon: "bolt"
    label: "Power"

    BatteryTone {
        id: tone
        info: card.model.laptopInfo
    }

    // The laptop: the percent in display type, its name and time left, the glyph.
    RowLayout {
        visible: card.laptop !== null
        Layout.fillWidth: true
        spacing: Look.space.md

        Row {
            Layout.alignment: Qt.AlignBottom
            Label {
                id: hero
                role: "display"
                tabular: true
                color: tone.number
                text: card.model.laptopInfo?.percent ?? ""
            }
            Label {
                anchors.baseline: hero.baseline
                leftPadding: Look.space.xs / 2
                role: "headline"
                color: tone.number
                text: "%"
            }
        }
        Column {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBottom
            Layout.bottomMargin: Look.space.xs / 2
            spacing: Look.space.xs / 2

            Label {
                role: "bodyStrong"
                text: "This laptop"
            }
            Label {
                visible: text !== ""
                width: parent.width
                elide: Text.ElideRight
                role: "bodySmall"
                tabular: true
                color: tone.level !== "normal" ? tone.warn : Theme.onSurfaceVariant
                text: card.laptop ? card.model.timeText(card.laptop) : ""
            }
        }
        Icon {
            Layout.alignment: Qt.AlignBottom
            name: Battery.glyphOf(card.model.laptopInfo)
            size: Look.icon.lg
            filled: true
            color: tone.icon
        }
    }
    // Its level.
    Rectangle {
        visible: card.laptop !== null
        Layout.fillWidth: true
        implicitHeight: Look.space.xs + Look.space.xs / 2
        radius: Look.radiusFull
        color: Theme.surfaceContainerHighest

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, card.laptop?.level ?? 0))
            height: parent.height
            radius: Look.radiusFull
            color: tone.icon
        }
    }

    // The devices and peripherals, four to a row, at the card's one gap.
    Flow {
        id: ringFlow
        visible: card.model.others.length > 0
        Layout.fillWidth: true
        spacing: Look.space.sm

        Repeater {
            model: card.model.others

            BatteryRing {
                required property var modelData
                width: (ringFlow.width - 3 * ringFlow.spacing) / 4
                glyph: modelData.glyph
                name: modelData.name
                level: modelData.level
                charging: modelData.charging
                away: modelData.away
            }
        }
    }
}
