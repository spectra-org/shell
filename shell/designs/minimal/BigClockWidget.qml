import Quickshell
import QtQuick
import Quickshell.Wayland
import "../../modules/clock"
import "../../modules/calendar"

// The big clock (163), one window per screen (DesktopWidget): the lock's
// clock and date where the lock draws them on this screen, under windows.
// The window covers the whole screen and ignores reserved space, as the lock
// does, so a dock or the bar changing its zone never moves it. Moves to a
// free monitor while its own is busy (`follow`, 120), taking that monitor's
// lock position, and back.
DesktopWidget {
    id: widget

    readonly property var conf: BigClock.widget

    group: "clock"
    homeSpot: "center"
    fullScreen: true
    atX: body.asLock ? Look.lockSplitInset : null
    boxWidth: body.width
    boxHeight: body.height
    cardWidth: body.box.width
    follow: conf.follow ?? "busy"
    candidates: (conf.follow_monitors ?? []).length > 0 ? (conf.follow_targets ?? []) : []
    card: body.box
    maskItem: body.box
    WlrLayershell.namespace: "spectra-clock-widget"

    SystemClock {
        id: clock
        enabled: widget.visible && BigClock.driftRange > 0
        precision: SystemClock.Minutes
    }
    // The calendar's stopped clock when set (gallery only), as the lock.
    readonly property int minutes: Math.floor((Calendar.fixedNow ?? clock.date).getTime() / 60000)

    BigClockFace {
        id: body
        screenName: widget.screenName
        screenW: widget.screen?.width ?? 2560
        screenH: widget.screen?.height ?? 1440
        offset: BigClock.driftAt(widget.minutes, screenW, screenH)
    }
}
