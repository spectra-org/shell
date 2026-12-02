import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/stats/gameformat.js" as F
import ".."
import "../blocks"

// The FPS card: the frame rate big, 1% low, frame time and the
// worst frame beside it, the two-minute frame-time graph under it. Only
// with FPS data (MangoHud): the panel leaves the card out without it
// (`spectra game status` says how to set it up).
//   fps: {fps, frametime_ms, low1, max_ms, graph}
Card {
    id: root

    property var fps: null

    level: "normal"
    radius: Look.radiusNormal
    spacing: Look.space.sm

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.sm

        Label {
            Layout.alignment: Qt.AlignBaseline
            role: "display"
            tabular: true
            text: F.num(root.fps?.fps)
        }
        Label {
            Layout.alignment: Qt.AlignBaseline
            Layout.fillWidth: true
            role: "body"
            color: Theme.onSurfaceVariant
            text: "fps"
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Look.space.md

        Repeater {
            model: root.fps ? [["1% low", F.num(root.fps.low1)], ["frame", F.num(root.fps.frametime_ms, 1) + " ms"], ["max", F.num(root.fps.max_ms) + " ms"]] : []

            Row {
                required property var modelData
                spacing: Look.space.xs

                Label {
                    role: "bodySmall"
                    color: Theme.onSurfaceVariant
                    text: parent.modelData[0]
                }
                Label {
                    role: "label"
                    tabular: true
                    text: parent.modelData[1]
                }
            }
        }
    }

    FrameGraph {
        Layout.fillWidth: true
        Layout.preferredHeight: Look.gameGraphHeight
        graph: root.fps?.graph ?? []
        maxMs: root.fps?.max_ms ?? 0
    }

    RowLayout {
        Layout.fillWidth: true

        Label {
            Layout.fillWidth: true
            role: "caption"
            color: Theme.onSurfaceVariant
            text: "2 min ago"
        }
        Label {
            role: "caption"
            color: Theme.onSurfaceVariant
            text: "now"
        }
    }
}
