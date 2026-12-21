pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick

// The windows per workspace, from each window's own workspace. Data only.
//
// Quickshell's per-workspace lists (HyprlandWorkspace.toplevels) can keep
// a window after it left: its j/clients refresh moves a window to another
// list without taking it out of the old one, so an answer that crosses a
// move event (the desktop widgets and the sharing frame refresh often)
// leaves the window on both. A window's `workspace` is set by every event
// and refresh, so the next one corrects it. That next one is made sure
// of: after moves and monitor changes settle, Hyprland is asked again
// (twice per burst at most: once settled, once a second later for an
// answer that was already on its way).
Singleton {
    id: root

    // The windows on a workspace, in the order they opened.
    function on(ws): var {
        if (ws === null || ws === undefined)
            return [];
        return Hyprland.toplevels.values.filter(t => t.workspace === ws);
    }

    function refresh(): void {
        Hyprland.refreshToplevels();
        Hyprland.refreshWorkspaces();
    }

    Timer {
        id: settled
        interval: 250
        onTriggered: {
            root.refresh();
            again.restart();
        }
    }

    Timer {
        id: again
        interval: 1000
        onTriggered: root.refresh()
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            switch (event.name) {
            case "openwindow":
            case "closewindow":
            case "movewindowv2":
            case "createworkspacev2":
            case "destroyworkspacev2":
            case "moveworkspacev2":
            case "monitoraddedv2":
            case "monitorremovedv2":
            case "configreloaded":
                settled.restart();
            }
        }
    }
}
