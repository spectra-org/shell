import Quickshell
import QtQuick
import Quickshell.Wayland
import "../../modules/clock"
import "../../modules/calendar"

// The big clock (163), one window per screen (DesktopWidget): the lock's
// clock and date in the centre, under windows, drifting against burn-in.
// Moves to a free monitor while its own is busy (`follow`, 120) and back.
DesktopWidget {
    id: widget

    readonly property var conf: BigClock.widget

    group: "clock"
    homeSpot: "center"
    cardWidth: body.width
    follow: conf.follow ?? "busy"
    candidates: (conf.follow_monitors ?? []).length > 0 ? (conf.follow_targets ?? []) : []
    card: body
    maskItem: body.face
    WlrLayershell.namespace: "spectra-clock-widget"

    SystemClock {
        id: clock
        enabled: widget.visible
        precision: SystemClock.Minutes
    }
    // The calendar's stopped clock when set (gallery only), as the lock.
    readonly property int minutes: Math.floor((Calendar.fixedNow ?? clock.date).getTime() / 60000)

    BigClockFace {
        id: body
        screenW: widget.screen?.width ?? 2560
        screenH: widget.screen?.height ?? 1440
        range: BigClock.driftRange
        offset: BigClock.driftAt(widget.minutes, screenW, screenH)
    }
}
