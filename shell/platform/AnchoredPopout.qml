pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick

// A popout's window beside a host's window (shared surface helper, 198: a
// design may use it and draws the body inside): its own layer window on the
// host's screen, anchored to the same edge, full height (exclusiveZone 0
// puts it after the host's reserved space). Only `shape` takes input.
// Hover-opened it never takes the keyboard; pinned it takes the keyboard and
// a click outside it and the host closes it (FocusGrab). Mapped only while
// open or moving (a mapped window costs a render thread and a GPU context).
//   controller:   the host's PopoutState
//   anchorWindow: the host's window (allowed during the focus grab)
//   atRight:      the host is on the right edge
//   shape:        the body's drawn shape (the input region)
//   progress:     the body's open motion, 0 when closed
//   namespace:    the layer's namespace (set before it first maps)
PanelWindow {
    id: win

    required property var controller
    required property var anchorWindow
    required property bool atRight
    property Item shape: null
    property real progress: 0
    property string namespace: "spectra-popout"

    anchors {
        top: true
        bottom: true
        left: !win.atRight
        right: win.atRight
    }
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: win.namespace
    WlrLayershell.keyboardFocus: win.grabbing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    readonly property bool up: win.controller.shown || win.progress > 0
    visible: (anchorWindow?.visible ?? false) && up
    mask: Region {
        item: win.up ? win.shape : null
    }

    readonly property bool grabbing: controller.shown && controller.pinned

    // The grab gives the keyboard to the window under the pointer: after a
    // click on the entry that is the host's, so Esc must close from there too.
    Item {
        parent: win.anchorWindow?.contentItem ?? null
        focus: win.grabbing
        Keys.onEscapePressed: win.controller.close()
    }

    FocusGrab {
        want: win.grabbing && win.up
        windows: [win, win.anchorWindow]
        onCleared: win.controller.close()
    }
}
