pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import ".."
import "../blocks"

// The sound card: the game's own volume, the voice chat app's
// and the mic, each a slider; the mic has a mute button (red while muted).
// A source that isn't there (no stream yet) is dimmed and inert.
//   rows: [{key, glyph, name, ok, volume, muted}] (game, voice, mic)
//   moved(key, v), stepped(key, dir), muteClicked(key)
Card {
    id: root

    property var rows: []

    signal moved(string key, real v)
    signal stepped(string key, int dir)
    signal muteClicked(string key)

    level: "normal"
    radius: Look.radiusNormal
    spacing: Look.space.sm

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.xs

        Icon {
            name: "tune"
            size: Look.icon.sm
            color: Theme.onSurfaceVariant
        }
        Label {
            role: "label"
            color: Theme.onSurfaceVariant
            text: "Sound"
        }
    }

    Repeater {
        model: root.rows

        RowLayout {
            id: row
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredHeight: Look.control.sm
            spacing: Look.space.sm
            opacity: row.modelData.ok ? 1 : Look.stateLayer.disabled

            Icon {
                name: row.modelData.glyph
                size: Look.icon.sm
                color: Theme.onSurfaceVariant
            }
            Label {
                Layout.preferredWidth: Look.gameMeterWidth - Look.icon.sm
                role: "body"
                elide: Text.ElideRight
                text: row.modelData.name
            }
            Slider {
                Layout.fillWidth: true
                orientation: Qt.Horizontal
                thickness: Look.gameTrack
                interactive: row.modelData.ok
                accent: row.modelData.muted ? Theme.outline : Theme.primary
                value: row.modelData.volume
                Accessible.role: Accessible.Slider
                Accessible.name: row.modelData.name + " volume"
                onMoved: v => root.moved(row.modelData.key, v)
                onStepped: dir => root.stepped(row.modelData.key, dir)
            }
            IconButton {
                size: "sm"
                icon: row.modelData.muted ? (row.modelData.key === "mic" ? "mic_off" : "volume_off") : (row.modelData.key === "mic" ? "mic" : "volume_up")
                iconFilled: true
                enabled: row.modelData.ok
                fill: row.modelData.muted ? Theme.error : Look.surfaceColor("high")
                contentColor: row.modelData.muted ? Theme.onError : Theme.onSurface
                accessibleName: (row.modelData.muted ? "Unmute " : "Mute ") + row.modelData.name
                onClicked: root.muteClicked(row.modelData.key)
            }
        }
    }
}
