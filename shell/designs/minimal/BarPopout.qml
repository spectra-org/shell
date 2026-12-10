pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick

// A bar popout's window: its own layer window on the bar's screen,
// beside the bar (anchored to the same edge, full height; exclusiveZone 0
// puts it after the bar's reserved space). Only the shape takes input
// (mask). Shows BarPopoutBody with `content`, driven by `controller`
// (BarPopoutState). Hover-opened it never takes the keyboard; pinned
// (a click on the entry) it takes the keyboard (Esc closes) and a click outside it
// and the bar closes it (focus grab).
//   controller: the bar's BarPopoutState
//   barWindow:  the bar's window (allowed during the focus grab)
//   atRight:    the bar is on the right edge
//   content:    the content component (sized by its implicit size)
PanelWindow {
    id: win

    required property var controller
    required property var barWindow
    required property bool atRight
    property Component content: null

    anchors {
        top: true
        bottom: true
        left: !win.atRight
        right: win.atRight
    }
    // Room for the overshoot of the grow motion and the fillets.
    implicitWidth: Math.ceil(Look.barPopoutMaxWidth * 1.1) + Look.radiusNormal
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "spectra-bar-popout"
    WlrLayershell.keyboardFocus: win.grabbing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    // Mapped from the grow's start to the shrink's end only: a mapped window
    // costs a render thread and a GPU context (148). Hyprland must not fade
    // it over the popout's own motion: a `no_anim` layer rule for
    // spectra-bar-popout (programs.spectra.hyprland).
    readonly property bool up: win.controller.shown || body.progress > 0
    visible: (barWindow?.visible ?? false) && up
    mask: Region {
        item: win.up ? body.shape : null
    }

    readonly property bool grabbing: controller.shown && controller.pinned

    HyprlandFocusGrab {
        active: win.grabbing && win.up
        windows: [win, win.barWindow]
        onCleared: win.controller.close()
    }

    BarPopoutBody {
        id: body
        anchors.fill: parent
        shown: win.controller.shown
        atRight: win.atRight
        anchorY: win.controller.anchorY
        content: win.content
        pinned: win.controller.pinned
        onHoveredChanged: win.controller.setPopoutHovered(hovered)

        focus: true
        Keys.onEscapePressed: win.controller.close()
    }
}
