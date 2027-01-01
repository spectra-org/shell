pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../modules/osd"

// Edge hover for the OSD, one per screen: a thin transparent strip on the edge
// where the OSD sits, as long as the OSD and centred like it. The pointer on it
// shows the OSD at once; the OSD hides hide_delay_ms after the pointer leaves
// strip and OSD. Only with `[osd] hover`, and not while a fullscreen window has
// the screen. Caelestia (GPL-3.0) shows its OSD on hovering the same spot; this
// is an own strip window, not a port.
//   osd: this screen's OsdPanel (its edge, rows and content size)
PanelWindow {
    id: strip

    required property var osd
    // This screen's name, from the Variants model: reading `screen` in the
    // binding below made a binding loop on `wanted` when the window mapped.
    required property string screenName

    readonly property bool wanted: Osd.hoverOn(screenName) && osd.rows.length > 0
    // On an edge another monitor touches the pointer crosses on its way
    // over: there the strip is wider (no screen edge stops the pointer) and
    // the OSD shows only after the pointer rests on it (Look.osdDwellMs).
    readonly property bool shared: Screens.edgeShared(screenName, osd.edge)
    readonly property int thickness: shared ? Look.osdStripShared : 1

    Timer {
        id: dwell
        interval: Look.osdDwellMs
        onTriggered: strip.report(true)
    }
    function hover(on: bool): void {
        if (on && shared) {
            dwell.restart();
        } else if (on) {
            report(true);
        } else {
            dwell.stop();
            report(false);
        }
    }
    onVisibleChanged: {
        if (!visible)
            hover(false);
    }

    // The name reported with true, so the entry is cleared by that name even
    // when `screen` is null by then.
    property string hoverName: ""
    function report(on: bool): void {
        if (on) {
            hoverName = screenName;
            Osd.setStripHovered(hoverName, true);
        } else {
            Osd.setStripHovered(hoverName, false);
            hoverName = "";
        }
    }
    Component.onDestruction: report(false)

    // Along a left or right edge the strip is `thickness` wide, on the top or
    // bottom that high.
    readonly property bool _side: osd.edge === "left" || osd.edge === "right"

    anchors.right: osd.edge === "right"
    anchors.left: osd.edge === "left"
    anchors.top: osd.edge === "top"
    anchors.bottom: osd.edge === "bottom"
    implicitWidth: _side ? thickness : Math.max(1, osd.contentWidth)
    implicitHeight: _side ? Math.max(1, osd.contentHeight) : thickness
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-osd-hover"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    visible: wanted

    // Recreated on every show: a handler kept across an unmap could still
    // think it's hovered (Wayland may send no leave then).
    Loader {
        anchors.fill: parent
        active: strip.visible

        sourceComponent: Item {
            Component.onDestruction: strip.hover(false)

            HoverHandler {
                onHoveredChanged: strip.hover(hovered)
            }
        }
    }
}
