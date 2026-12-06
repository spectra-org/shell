import QtQuick
import "../shell/designs/minimal"
import "../shell/modules/clock"

// The big clock (163) on a desktop with nothing else on it: drift off
// (centred), and on at two times of its two-hour loop (15 and 105 minutes
// in: right and below, left and above). The drift range comes from the
// state; the minutes are the fake time.
//   (states) centred, drift 15 min, drift 105 min
Page {
    id: page
    readonly property var galleryStates: ({
            "centred": clock(false),
            "drift 15 min": clock(true),
            "drift 105 min": clock(true)
        })

    function clock(drift: bool): var {
        return {
            clock: {
                widget: {
                    enable: true,
                    monitor: "main",
                    monitors: ["DP-1"],
                    follow: "busy",
                    follow_monitors: [],
                    follow_targets: [],
                    drift: drift
                },
                hidden: false
            }
        };
    }

    readonly property int minutes: Cells.variant === "drift 15 min" ? 15 : Cells.variant === "drift 105 min" ? 105 : 0

    SceneCase {
        label: Cells.variant

        SceneDesk {
            id: desk
            dock: false

            BigClockFace {
                screenW: 1920
                screenH: 1080
                x: desk.areaX + (desk.areaW - width) / 2
                y: desk.areaY + (desk.areaH - height) / 2
                range: BigClock.driftRange
                offset: BigClock.driftAt(page.minutes, screenW, screenH)
            }
        }
    }
}
