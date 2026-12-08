import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../platform"
import "../../modules/dock"
import "../../modules/bar"
import "../../modules/stats"
import "../../modules/calendar"
import "../../modules/media"

// The dock window on one screen edge: WidgetDockBody in a layer window on the
// Top layer. Mapped while a widget is set to show in it on this screen (or
// the slide out runs), not on the other screens (148): a mapped window costs
// a render thread and a GPU context. A `no_anim` layer rule keeps Hyprland's
// fade off the slide. Hidden: no input (empty mask), nothing reserved.
//
// The window itself reserves nothing and ignores other windows' reserved
// space (ExclusionMode.Ignore), so it never jumps when the bar or the game
// panel reserve theirs; it sits at a margin from the screen edge (on the
// bar's edge: the bar's width). A 1 px window beside it (`zone`, no input,
// nothing drawn) reserves the dock's width; reserved space adds up per
// edge, so on the bar's edge the strip is the bar plus the dock. The zone
// is applied when the slide in starts and kept until the slide out ends.
//
// Game mode on this edge (the stats panel's): with [gaming] dock = "replace"
// the dock slides out and gives its zone back at once (the panel takes its own:
// windows re-tile once); "stack": it stays, moved beside the panel.
//
// The calendar's popover, sheet, quick add and editor, and the media section's
// player list take the keyboard (Esc, typing) and a focus grab: a click
// elsewhere closes them.
//
// Retracting (Dock.retracts, 167): unmapped and nothing reserved until
// spectra:dock opens it; it then slides in as above, with its zone (or none
// with [dock] open = "overlay"). stay_open = false: while open it takes the
// keyboard and a focus grab, Esc or a click outside closes it.
//   edge: "left" | "right"
PanelWindow {
    id: win

    property string edge: "right"

    readonly property string screenName: screen?.name ?? ""
    readonly property var bar: BarConfig.forScreen(screenName)
    readonly property bool merged: (bar.enable ?? true) && (bar.position ?? "left") === edge
    readonly property real barReserve: Look.barWidth + 2 * Look.barMargin
    readonly property var column: Dock.column(screenName, edge)
    readonly property bool gameHere: Stats.panelOn(screenName, edge)
    readonly property bool replaced: Stats.dockReplaced(screenName, edge)
    // Retracting (167): hidden until spectra:dock opens it.
    readonly property bool retracted: Dock.retracted(screenName)
    // Opened with stay_open = false: a popout, Esc or a click outside closes it.
    readonly property bool popout: !Dock.stayOpen && Dock.retracts(screenName) && Dock.isOpen(screenName) && wanted
    readonly property bool wanted: dock.fitting.length > 0 && !replaced && !retracted
    readonly property bool up: wanted || dock.progress > 0

    // Beside the game panel while stacked (moves with it).
    property real stackShift: gameHere && !replaced ? Look.statsWidth : 0
    Behavior on stackShift {
        SpatialAnim {}
    }

    anchors {
        top: true
        bottom: true
        left: win.edge === "left"
        right: win.edge === "right"
    }
    margins {
        left: win.edge === "left" ? win.offset : 0
        right: win.edge === "right" ? win.offset : 0
    }
    readonly property real offset: (merged ? barReserve - dock.lead : 0) + stackShift
    implicitWidth: Math.max(1, dock.implicitWidth)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "spectra-dock"
    WlrLayershell.keyboardFocus: grabbing || popout ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: (column.length > 0 && !retracted) || dock.progress > 0
    mask: Region {
        item: win.up ? dock.box : null
    }

    readonly property bool grabbing: (Calendar.interacting(screenName) && dock.fitting.includes("calendar")) || (screenName !== "" && Media.listOn === screenName && dock.fitting.includes("media"))

    FocusGrab {
        want: win.grabbing || win.popout
        windows: [win]
        onCleared: {
            Calendar.closeAll();
            Media.closeList();
            if (win.popout)
                Dock.close(win.screenName);
        }
    }

    // Before the sections' own Esc: an open form takes it first (grabbing).
    Shortcut {
        sequence: "Escape"
        enabled: win.popout && !win.grabbing
        onActivated: Dock.close(win.screenName)
    }

    WidgetDockBody {
        id: dock
        anchors.fill: parent
        edge: win.edge
        sections: win.column
        shown: win.wanted
        merged: win.merged
        inset: win.merged && !Look.barFloating ? Look.dockOverlap : 0
        fillets: !win.merged || (win.bar.corners ?? "all") !== "square"
        separate: Dock.separate
        screenName: win.screenName
        dpr: win.screen?.devicePixelRatio ?? 1
    }

    // What doesn't fit floats (Dock.holds), and the bar learns which of its
    // fillets the dock covers.
    function report(): void {
        for (const g of Dock.groups)
            Dock.setOverflow(g, screenName, column.some(s => s.group === g) && dock.heights[g] !== undefined && !dock.fitting.includes(g));
        Dock.setJoin(screenName, edge, merged ? dock.join : "");
    }
    Connections {
        target: dock
        function onFittingChanged() {
            Qt.callLater(win.report);
        }
        function onJoinChanged() {
            Qt.callLater(win.report);
        }
        function onHeightsChanged() {
            Qt.callLater(win.report);
        }
    }
    onMergedChanged: Qt.callLater(report)
    Component.onDestruction: {
        for (const g of Dock.groups)
            Dock.setOverflow(g, screenName, false);
        Dock.setJoin(screenName, edge, "");
    }

    // The reserved width: set when the slide in starts, dropped when the
    // slide out ends (at once when game mode replaces the dock).
    // A binding, not set by hand: a dock that moves to another monitor (a
    // config change) or empties out can never leave its zone behind here.
    // An opened retracting dock with open = "overlay" reserves nothing.
    readonly property real zone: (wanted || (!replaced && dock.progress > 0)) && Dock.reserves(screenName) ? dock.zoneWidth : 0

    PanelWindow {
        screen: win.screen
        anchors {
            top: true
            bottom: true
            left: win.edge === "left"
            right: win.edge === "right"
        }
        implicitWidth: 1
        visible: win.visible
        exclusiveZone: win.zone
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "spectra-dock-zone"
        color: "transparent"
        mask: Region {}
    }
}
