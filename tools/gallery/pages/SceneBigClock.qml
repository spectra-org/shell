import QtQuick
import "../shell/designs/minimal"
import "../shell/modules/clock"

// The big clock (163) on a desktop with nothing else on it, where the lock
// draws its clock on this screen (BigClockLock checks the pixels): still
// (the default), and drifting at two times of its two-hour loop (15 and 105
// minutes in: right and below, then left (held clear of the bar) and above).
// The drift comes from the state; the minutes are the fake time.
//   (states) still, drift 15 min, drift 105 min
Page {
    id: page
    readonly property var galleryStates: ({
            "still": clock(false),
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
                screenName: "DP-1"
                screenW: desk.width
                screenH: desk.height
                offset: BigClock.driftAt(page.minutes, screenW, screenH)
            }
        }
    }
}
