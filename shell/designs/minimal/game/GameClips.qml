import QtQuick
import QtQuick.Layouts
import "../../../core"
import ".."
import "../blocks"

// Clips: "Save last 30 s" (the replay buffer, `[gaming.clips]`)
// and a screenshot of the game's monitor. The header says whether the
// buffer runs, the last saved file, or why it stopped. Clips off: only the
// screenshot, and how to turn them on.
//   clips: {enable, active, length_s, saved, error} or null
//   save(), screenshot(): the buttons
Card {
    id: root

    property var clips: null

    signal save
    signal screenshot

    readonly property bool on: clips?.enable ?? false

    level: "normal"
    radius: Look.radiusNormal
    spacing: Look.space.sm

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.xs

        Icon {
            name: "movie"
            size: Look.icon.sm
            color: Theme.onSurfaceVariant
        }
        Label {
            role: "label"
            color: Theme.onSurfaceVariant
            text: "Clips"
        }
        Item {
            Layout.fillWidth: true
        }
        Rectangle {
            visible: root.on && (root.clips?.active ?? false)
            width: Look.space.sm
            height: width
            radius: width / 2
            color: Theme.error
        }
        Label {
            Layout.maximumWidth: Look.statsWidth / 2
            role: "caption"
            elide: Text.ElideMiddle
            color: root.clips?.error ? Theme.error : Theme.onSurfaceVariant
            text: !root.on ? "off" : root.clips.error ? "stopped" : root.clips.saved ? "saved " + root.clips.saved : root.clips.active ? "replay on" : "waiting"
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.sm

        Button {
            Layout.fillWidth: true
            visible: root.on
            enabled: root.clips?.active ?? false
            icon: "history"
            text: "Save last " + (root.clips?.length_s ?? 30) + " s"
            onClicked: root.save()
        }
        Label {
            Layout.fillWidth: true
            visible: !root.on
            role: "bodySmall"
            wrapMode: Text.Wrap
            color: Theme.onSurfaceVariant
            text: "Turn on with [gaming.clips] enable = true"
        }
        IconButton {
            icon: "screenshot_monitor"
            accessibleName: "Screenshot of the game"
            onClicked: root.screenshot()
        }
    }
}
