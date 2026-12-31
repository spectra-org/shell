import QtQuick
import Quickshell.Hyprland

// Hyprland's focus grab on `windows` while `want`, started once this item's
// window has the keyboard. Hyprland drops every focus grab when a layer's
// commit turns it Exclusive, so a grab sent before that commit (a late
// frame) is cleared at once; the keyboard enter comes with that commit, so
// after it the grab holds. `fallback` ms without the keyboard (another layer
// has it): started anyway. `cleared`: a click outside them.
Item {
    id: root

    property bool want: false
    property var windows: []
    property int fallback: 1000
    property bool live: false

    readonly property bool keyboard: Window.active

    signal cleared

    onWantChanged: {
        if (want) {
            live = keyboard;
            if (!live)
                late.restart();
        } else {
            late.stop();
            live = false;
        }
    }
    onKeyboardChanged: {
        if (keyboard && want && !live) {
            late.stop();
            live = true;
        }
    }

    Timer {
        id: late
        interval: root.fallback
        onTriggered: root.live = root.want
    }

    HyprlandFocusGrab {
        active: root.live
        windows: root.windows
        onCleared: root.cleared()
    }
}
