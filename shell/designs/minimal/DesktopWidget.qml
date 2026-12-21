import Quickshell
import Quickshell.Hyprland
import QtQuick
import Quickshell.Wayland
import "../../modules/placement"

// A desktop widget's window on one screen, on the Bottom layer (above the
// wallpaper, under windows). The window is the card plus room for its shadow;
// the input region is the card only (mask). Keeps clear of the bar.
//
// Placement: the window requests a spot when this screen is the widget's home
// and shows whichever instance of its group Placement puts here. Moving slides
// the card out, then in at the new place; the window is mapped or unmapped only
// while the card is out of sight, so Hyprland's layer fade has nothing to show.
//
// A widget that grows (the calendar) sets boxWidth/boxHeight to its largest
// size (keep it fixed: a window that resizes while shown jumps on Hyprland),
// maskItem to the card (a direct child of the content: the input region and what
// slides out), `hold` to stay put while it grows, `keyboard` to take the
// keyboard on a click (focusLost() when it goes elsewhere: a click or, with
// follow_mouse, the pointer on a window), and `grabbing` for a modal form: the
// keyboard and a focus grab (a click outside emits grabCleared()). A grab holds
// the pointer and keyboard outside the card, so only while a form is open.
//
// The input region is numbers (the mask item's rect plus the slide), not
// Region.item: Quickshell recomputes an item region only when that item's own
// x/y/size change, not when a parent moves, so the card lost input after a move.
PanelWindow {
    id: widget

    required property string group
    // This screen is the widget's home and the widget is on.
    property bool available: false
    property string homeSpot: "top-right"
    property int cardWidth: 360
    property string follow: "covered"
    // Monitor names after home; empty: every monitor left to right.
    property var candidates: []
    // The content; it sits at (0, 0) in the sliding item.
    default property alias content: slider.data
    property Item card: null
    // The window's content size (default: the card).
    property int boxWidth: cardWidth
    property int boxHeight: cardHeight
    // Placement changes wait while held.
    property bool hold: false
    // Takes the keyboard when clicked (or hovered, with follow_mouse); never
    // holds it (focusLost()).
    property bool keyboard: false
    // Takes the keyboard (Esc) and a focus grab (a click elsewhere clears it).
    property bool grabbing: false
    // The input region and what slides out; a direct child of the content
    // (default: the whole box).
    property Item maskItem: null
    // The window covers the whole screen and ignores the reserved space
    // (bar, docks), so the content places itself against the screen and
    // never moves when a zone changes; set boxWidth/boxHeight to the screen.
    // `atX`: the card's left as a share of the screen width (null: centred),
    // for the "covered" check.
    property bool fullScreen: false
    property var atX: null

    signal grabCleared
    // The window had the keyboard and lost it.
    signal focusLost
    // The window has the keyboard.
    readonly property bool hasKeyboard: slider.Window.active
    // The pointer is on the card.
    readonly property bool pointerInside: hover.hovered
    onHasKeyboardChanged: if (!hasKeyboard)
        focusLost()

    // The widgets whose monitor the daemon remembers by hand (120).
    readonly property bool pickable: ["media", "weather", "calendar", "music"].includes(group)

    readonly property string screenName: screen?.name ?? ""
    readonly property string requestId: group + ":" + screenName
    readonly property int room: fullScreen ? 0 : Look.shadowRoom
    // The card keeps Look.widgetEdge to the screen edge.
    readonly property int edge: Math.max(0, Look.widgetEdge - room)
    readonly property int cardHeight: card?.height ?? 0
    // The room a card may take: the screen minus the reserved space (the bar)
    // and the widget edge.
    readonly property var reserved: Hyprland.monitors.values.find(m => m.name === widget.screenName)?.lastIpcObject?.reserved ?? [0, 0, 0, 0]
    readonly property int usableW: (screen?.width ?? 100000) - (reserved[0] ?? 0) - (reserved[2] ?? 0) - 2 * Look.widgetEdge
    readonly property int usableH: (screen?.height ?? 100000) - (reserved[1] ?? 0) - (reserved[3] ?? 0) - 2 * Look.widgetEdge
    // The mask item's rect in the box.
    readonly property real maskX: maskItem ? maskItem.x : 0
    readonly property real maskY: maskItem ? maskItem.y : 0
    readonly property real maskW: maskItem ? maskItem.width : boxWidth
    readonly property real maskH: maskItem ? maskItem.height : boxHeight

    readonly property var request: available && screenName !== "" ? {
        group: widget.group,
        home: widget.screenName,
        spot: widget.homeSpot,
        w: widget.cardWidth,
        h: widget.cardHeight,
        margin: Look.widgetEdge,
        follow: widget.follow,
        candidates: widget.candidates,
        full: widget.fullScreen,
        atX: widget.atX
    } : null
    readonly property var target: Placement.at(group, screenName)

    // What is shown here: the spot, the instance, and the slide (0 in
    // place, 1 out of the window).
    property string spot: homeSpot
    property string shownId: ""
    property bool showing: false
    property real slide: 0
    property bool busy: false

    // Deferred: handing it over synchronously fed back into `request`
    // (a binding loop at start).
    onRequestChanged: Qt.callLater(() => Placement.set(widget.requestId, widget.request))
    onTargetChanged: sync()
    Component.onCompleted: {
        Placement.set(requestId, request);
        sync();
    }
    Component.onDestruction: Placement.set(requestId, null)
    onHoldChanged: {
        if (!hold)
            sync();
    }

    // One motion per change: a new target while the card slides turns the
    // motion around (back in, or on out from where it is) instead of finishing
    // it first, and a card that has slid out goes to the newest target.
    function sync(): void {
        if (hold || arrive.running)
            return;
        const t = target;
        if (t === null) {
            if (!showing)
                return;
            // Moved to another screen: slide out first. Gone: hide at once.
            if (Placement.isPlaced(shownId))
                slideOut(leave);
            else {
                outAnim.stop();
                inAnim.stop();
                outAnim.after = null;
                showing = false;
                shownId = "";
                slide = 0;
                busy = false;
            }
        } else if (!showing) {
            spot = t.spot;
            shownId = t.id;
            if (t.moved) {
                // Arriving: wait for the old place to slide out.
                slide = 1;
                showing = true;
                busy = true;
                arrive.restart();
            } else {
                slide = 0;
                showing = true;
            }
        } else if (t.spot === spot && t.id === shownId) {
            if (outAnim.running) {
                outAnim.stop();
                outAnim.after = null;
                slideIn();
            }
        } else {
            slideOut(moveOn);
        }
    }

    function leave(): void {
        showing = false;
        shownId = "";
    }

    function moveOn(): void {
        const t = target;
        if (t === null) {
            leave();
            return;
        }
        spot = t.spot;
        shownId = t.id;
        slideIn();
    }

    function slideOut(then: var): void {
        outAnim.after = then;
        if (outAnim.running)
            return;
        inAnim.stop();
        busy = true;
        outAnim.restart();
    }

    function slideIn(): void {
        busy = true;
        inAnim.restart();
    }

    function done(): void {
        busy = false;
        sync();
    }

    // `center`: no anchors, the compositor centers it.
    anchors {
        top: widget.fullScreen || widget.spot.startsWith("top")
        bottom: widget.fullScreen || widget.spot.startsWith("bottom")
        left: widget.fullScreen || widget.spot.endsWith("left")
        right: widget.fullScreen || widget.spot.endsWith("right")
    }
    margins {
        top: widget.fullScreen ? 0 : widget.edge
        bottom: widget.fullScreen ? 0 : widget.edge
        left: widget.fullScreen ? 0 : widget.edge
        right: widget.fullScreen ? 0 : widget.edge
    }
    visible: showing && !remap.hold
    implicitWidth: boxWidth + 2 * room
    implicitHeight: Math.max(1, boxHeight + 2 * room)
    exclusionMode: fullScreen ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: grabbing ? WlrKeyboardFocus.Exclusive : keyboard ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"
    FullscreenRemap {
        id: remap
        window: widget
    }
    mask: Region {
        x: Math.floor(slider.x + widget.maskX)
        y: Math.floor(slider.y + widget.maskY)
        width: Math.ceil(widget.maskW)
        height: Math.ceil(widget.maskH)
    }

    // The grab starts a moment after the keyboard focus: started in the same
    // frame, Hyprland clears it at once.
    property bool grabLive: false
    onGrabbingChanged: {
        if (grabbing)
            grabDelay.restart();
        else {
            grabDelay.stop();
            grabLive = false;
        }
    }
    Timer {
        id: grabDelay
        interval: 80
        onTriggered: widget.grabLive = widget.grabbing
    }

    HyprlandFocusGrab {
        active: widget.grabLive && widget.visible
        windows: [widget]
        onCleared: widget.grabCleared()
    }

    // Out toward the nearest side edge; from the center, down.
    Item {
        id: slider
        readonly property int dirX: widget.spot.endsWith("right") ? 1 : widget.spot.endsWith("left") ? -1 : 0
        readonly property int dirY: dirX === 0 ? 1 : 0
        // Far enough to put the mask item just out of the window.
        readonly property real travel: dirX > 0 ? widget.boxWidth + widget.room - widget.maskX : dirX < 0 ? widget.room + widget.maskX + widget.maskW : widget.boxHeight + widget.room - widget.maskY

        x: widget.room + dirX * widget.slide * travel
        y: widget.room + dirY * widget.slide * travel
        width: widget.boxWidth
        height: widget.boxHeight

        // The input region is the card, so this is the pointer on the card.
        HoverHandler {
            id: hover
        }

        // A right click the card leaves alone opens "Show on" (120).
        TapHandler {
            enabled: widget.pickable && pick.menuOn
            acceptedButtons: Qt.RightButton
            onTapped: pick.toggle()
        }

        WidgetMonitorPick {
            id: pick
            x: widget.maskX
            y: widget.maskY
            width: widget.maskW
            height: widget.maskH
            group: widget.group
            screenName: widget.screenName
        }
    }

    SmallAnim {
        id: outAnim
        property var after: null

        target: widget
        property: "slide"
        to: 1
        onFinished: {
            const f = after;
            after = null;
            if (f)
                f();
            if (outAnim.after === null && !inAnim.running && !arrive.running)
                widget.done();
        }
    }

    LargeAnim {
        id: inAnim
        target: widget
        property: "slide"
        to: 0
        onFinished: widget.done()
    }

    // Arrival waits for the slide out on the other screen.
    Timer {
        id: arrive
        interval: outAnim.duration
        onTriggered: widget.slideIn()
    }
}
