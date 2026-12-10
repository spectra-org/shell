import QtQuick
import "../shell/core"
import "../shell/modules/idle"
import "../shell/designs/minimal"
import "../shell/designs/minimal/idle"
import "../shell/designs/minimal/blocks"

// The idle dim (166 ID1) from the daemon's state: dimmed with the hint,
// 30 s before the screens go off, over a screen with a bar and a window.
Page {
    readonly property var galleryState: ({
            idle: {
                enable: true,
                dim_after_s: 120,
                lock_after_s: 300,
                screens_off_after_s: 150,
                suspend_after_s: 600,
                respect_inhibitors: true,
                on_battery: true,
                dimmed: true,
                dim_hint: true
            }
        })

    Rectangle {
        width: 960
        height: 600
        color: Theme.surfaceContainerLowest
        clip: true

        Surface {
            width: Look.barWidth
            height: parent.height
            level: Look.barLevel
        }
        Surface {
            x: Look.barWidth + Look.space.lg
            y: Look.space.lg
            width: 560
            height: parent.height - 2 * Look.space.lg
            level: "high"
            radius: Look.radiusNormal
        }

        DimScrim {
            anchors.fill: parent
            shown: Idle.dimmed
            hint: Idle.dimHint
            secondsLeft: Idle.screensOffIn
        }
    }
}
