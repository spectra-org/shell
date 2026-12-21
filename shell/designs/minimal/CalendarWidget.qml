import QtQuick
import Quickshell.Wayland
import "../../modules/calendar"
import "calendar"

// Calendar widget, one window per screen (DesktopWidget): the card
// (CalendarWidgetContent) at its size. Moves to a free spot when covered like
// media and weather; placement always uses the collapsed card.
//
// Sizes: S, M, L from CalendarLook.width/Height ([calendar.widget] height sets
// the collapsed height). Expanded: at most CalendarLook.expanded and
// CalendarLook.expandedShare of the usable area. Every size is cut to the
// monitor's usable area (minus the bar's reserved space and the widget edge).
//
// Expanding: a click on the card makes Calendar.expandedOn this screen; the card
// grows out of its corner with the L layout pinned there, and placement holds
// until it collapses. The window keeps the expanded size all the time (input
// region: the card only): a layer surface that changes size while shown makes
// Hyprland place the new buffer before it re-anchors it, so the card jumps.
// The card takes the keyboard when clicked (Esc collapses it); expanded, it
// collapses when the keyboard goes elsewhere (a click on a window) or the
// pointer has been off the card for 0.8 s. Only while a popover,
// sheet or editor is open does it hold the keyboard with a Hyprland focus grab
// (a click outside collapses it): the expanded card alone never takes input
// outside itself.
DesktopWidget {
    id: widget

    readonly property var conf: Calendar.widgetConf
    readonly property string size: ["s", "m", "l"].includes(conf.size) ? conf.size : "m"
    readonly property bool expanded: screenName !== "" && Calendar.expandedOn === screenName
    readonly property bool canExpand: conf.expand !== false && size !== "l"

    readonly property int smallW: Math.min(CalendarLook.width[size], usableW)
    readonly property int smallH: Math.min(conf.height > 0 ? conf.height : CalendarLook.height[size], usableH)
    readonly property int largeW: canExpand ? Math.max(smallW, Math.round(Math.min(CalendarLook.expanded.w, usableW * CalendarLook.expandedShare.w))) : smallW
    readonly property int largeH: canExpand ? Math.max(smallH, Math.round(Math.min(CalendarLook.expanded.h, usableH * CalendarLook.expandedShare.h))) : smallH

    // 0 collapsed .. 1 expanded.
    property real grow: expanded ? 1 : 0
    Behavior on grow {
        LargeAnim {}
    }
    readonly property bool growing: grow > 0

    group: "calendar"
    homeSpot: conf.position ?? "top-left"
    cardWidth: smallW
    follow: conf.follow ?? "covered"
    candidates: (conf.follow_monitors ?? []).length > 0 ? (conf.follow_targets ?? []) : []
    card: collapsed
    boxWidth: largeW
    boxHeight: largeH
    hold: growing
    keyboard: canExpand
    grabbing: Calendar.interacting(screenName)
    maskItem: box
    onGrabCleared: Calendar.collapse()
    onFocusLost: if (expanded && !Calendar.interacting(screenName))
        Calendar.collapse()

    // Expanded, it collapses once the pointer has left the card for a moment
    // (a click on the desktop moves no keyboard focus).
    Timer {
        interval: 800
        running: widget.expanded && !widget.pointerInside && !Calendar.interacting(widget.screenName)
        onTriggered: Calendar.collapse()
    }
    WlrLayershell.namespace: "spectra-calendar-widget"

    // The collapsed card's size (what placement uses).
    Item {
        id: collapsed
        visible: false
        width: widget.smallW
        height: widget.smallH
    }

    CalendarWidgetContent {
        id: box
        readonly property bool atCenterX: !widget.spot.endsWith("left") && !widget.spot.endsWith("right")
        readonly property bool atCenterY: !widget.spot.startsWith("top") && !widget.spot.startsWith("bottom")

        layout: widget.expanded ? "l" : widget.size
        expanded: widget.expanded
        screenName: widget.screenName
        wantWidth: widget.expanded ? widget.largeW : widget.smallW
        wantHeight: widget.expanded ? widget.largeH : widget.smallH
        maxWidth: widget.boxWidth
        maxHeight: widget.boxHeight
        atRight: widget.spot.endsWith("right")
        atBottom: widget.spot.startsWith("bottom")
        width: widget.smallW + (widget.largeW - widget.smallW) * widget.grow
        height: widget.smallH + (widget.largeH - widget.smallH) * widget.grow
        x: atRight ? widget.boxWidth - width : atCenterX ? (widget.boxWidth - width) / 2 : 0
        y: atBottom ? widget.boxHeight - height : atCenterY ? (widget.boxHeight - height) / 2 : 0
        onExpandRequested: Calendar.expand(widget.screenName)
        onDismissed: Calendar.collapse()
    }
}
