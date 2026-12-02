import QtQuick
import Quickshell.Hyprland

// Hyprland's focus grab on `windows` while `want`, started a moment later:
// started in the same frame as the keyboard focus, before Hyprland has the
// layer's new keyboard mode, Hyprland clears it at once. `cleared`: a click
// outside them.
Item {
    id: root

    property bool want: false
    property var windows: []
    property bool live: false

    signal cleared

    onWantChanged: {
        if (want)
            delay.restart();
        else {
            delay.stop();
            live = false;
        }
    }

    Timer {
        id: delay
        interval: 80
        onTriggered: root.live = root.want
    }

    HyprlandFocusGrab {
        active: root.live
        windows: root.windows
        onCleared: root.cleared()
    }
}
