pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/stats"
import "../../../modules/stats/gameformat.js" as F
import ".."
import "../blocks"

// The game HUD strip, its pill: FPS, frame time, GPU temperature,
// the session time and the replay dot, separated by hairlines. Values
// default to the live ones; the gallery passes fakes.
Rectangle {
    id: root

    property var fps: Stats.fps
    property var gpuDetail: Stats.gpuDetail
    property var session: Stats.session
    property var clips: Stats.clips
    property real nowMs: Date.now()

    // Without FPS data the fps and ms parts are left out.
    readonly property var parts: (root.fps ? [
            {
                glyph: "",
                value: F.num(root.fps.fps),
                unit: "fps"
            },
            {
                glyph: "",
                value: F.num(root.fps.frametime_ms, 1),
                unit: "ms"
            }
        ] : []).concat([
        {
            glyph: "device_thermostat",
            value: F.num(root.gpuDetail?.temp_c) + "°",
            unit: ""
        },
        {
            glyph: "timer",
            value: F.sessionTime(root.session, root.nowMs),
            unit: ""
        }
    ]).filter(p => p.value !== "")

    implicitWidth: row.implicitWidth + 2 * Look.space.md
    implicitHeight: Look.control.sm
    radius: height / 2
    color: Look.surfaceColor("normal")

    Timer {
        interval: 1000
        repeat: true
        running: root.visible && root.session !== null
        onTriggered: root.nowMs = Date.now()
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: Look.space.md

        Repeater {
            model: root.parts

            RowLayout {
                id: part
                required property var modelData
                required property int index
                spacing: Look.space.xs

                Rectangle {
                    visible: part.index > 0
                    Layout.preferredWidth: Look.stroke.hairline
                    Layout.preferredHeight: Look.icon.sm
                    Layout.rightMargin: Look.space.sm
                    color: Theme.outlineVariant
                }
                Icon {
                    visible: part.modelData.glyph !== ""
                    name: part.modelData.glyph
                    size: Look.icon.sm
                    color: Theme.onSurfaceVariant
                }
                Label {
                    role: "bodyStrong"
                    tabular: true
                    text: part.modelData.value
                }
                Label {
                    visible: part.modelData.unit !== ""
                    role: "bodySmall"
                    color: Theme.onSurfaceVariant
                    text: part.modelData.unit
                }
            }
        }

        Rectangle {
            visible: root.clips?.active ?? false
            Layout.leftMargin: Look.space.xs
            Layout.preferredWidth: Look.space.sm
            Layout.preferredHeight: Look.space.sm
            radius: width / 2
            color: Theme.error
        }
    }
}
