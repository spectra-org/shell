pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../modules/osd"
import "../../modules/audio"

// OSD, one per screen: OsdPanelContent in its look; the drawer
// look in an EdgeDrawer. The window is the content plus room for its
// shadows, or the drawer with its fillets; the input region is the content
// or the drawer box only (mask). Never takes keyboard focus. Right edge, vertically centered
// (anchored to one edge only, the compositor centers it on the other axis).
// Orientation: "auto" follows the spot (the right edge: a column),
// "vertical" or "horizontal" force one.
PanelWindow {
    id: panel

    // This screen's name, from the Variants model: reading `screen` in the
    // bindings below made a binding loop on `visible` when the window mapped.
    required property string screenName

    // Entries this screen can show right now, in config order, joined. A
    // string, so it only changes when the content does (the daemon pushes a
    // new state object on every brightness write).
    readonly property string rowsKey: (Osd.info.entries ?? []).filter(e => e === "volume" ? Audio.sinkReady : e === "mic" ? Audio.sourceReady : e === "brightness" ? (Osd.brightness[panel.screenName] !== undefined || Osd.brightness[Osd.brightnessTarget] !== undefined) : e === "keyboard" ? Osd.kbd.max > 0 : false).join(",")
    // The Repeater's model: reassigned only when rowsKey changes, so the
    // sliders aren't rebuilt mid-drag.
    property var rows: []
    onRowsKeyChanged: rows = rowsKey === "" ? [] : rowsKey.split(",")
    Component.onCompleted: rows = rowsKey === "" ? [] : rowsKey.split(",")

    // The content's hover (reset when its handler is destroyed).
    // `hot` reports this panel's hover to Osd; false while unmapped.
    readonly property bool hoverNow: content.hoverNow
    readonly property bool hot: up && hoverNow
    // The name reported with true, so the entry is cleared by that name even
    // when `screen` is null by then (monitor unplugged under the pointer).
    property string hoverName: ""
    function reportHover(on) {
        if (on) {
            hoverName = screenName;
            Osd.setHovered(hoverName, true);
        } else {
            Osd.setHovered(hoverName, false);
            hoverName = "";
        }
    }
    onHotChanged: reportHover(hot)
    Component.onDestruction: reportHover(false)

    // The spot's edge (only the right edge for now) and the direction.
    readonly property string edge: "right"
    readonly property string orientation: Osd.info.orientation ?? "auto"
    readonly property bool vertical: orientation === "vertical" || (orientation !== "horizontal" && (edge === "left" || edge === "right"))
    // The content's size (the hover strip matches it).
    readonly property real contentWidth: content.width
    readonly property real contentHeight: content.height

    // drawer: joined to the edge, sliding out and back in; the window
    // covers the drawer and its fillets and is mapped until it is back
    // in. The other looks float Look.osdEdge off the edge, with room for
    // their shadows.
    readonly property bool isDrawer: content.look === "drawer"
    readonly property bool wanted: Osd.shown && Osd.visibleOn(screenName) && rows.length > 0
    readonly property int shadowRoom: isDrawer ? 0 : Look.shadowRoom

    anchors.right: true
    margins.right: isDrawer ? 0 : Math.max(0, Look.osdEdge - shadowRoom)
    implicitWidth: Math.max(1, isDrawer ? drawer.implicitWidth : content.width + 2 * shadowRoom)
    implicitHeight: Math.max(1, isDrawer ? drawer.implicitHeight : content.height + 2 * shadowRoom)
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    // Mapped while shown or sliding back in only (148); a `no_anim` layer
    // rule keeps Hyprland's fade off the drawer's own motion. The content's
    // size comes from tokens, so the hover strip has it while this is
    // unmapped.
    readonly property bool up: wanted || (isDrawer && drawer.progress > 0)
    visible: up
    mask: Region {
        item: panel.up ? (panel.isDrawer ? drawer.box : content) : null
    }

    EdgeDrawer {
        id: drawer
        visible: panel.isDrawer
        anchors.fill: parent
        edge: panel.edge
        shown: panel.isDrawer && panel.wanted
        boxWidth: content.width
        boxHeight: content.height
    }

    OsdPanelContent {
        id: content
        parent: panel.isDrawer ? drawer.slot : panel.contentItem
        x: panel.shadowRoom
        y: panel.shadowRoom
        rows: panel.rows
        monitor: panel.screenName
        vertical: panel.vertical
        active: panel.wanted
        visible: panel.up
    }
}
