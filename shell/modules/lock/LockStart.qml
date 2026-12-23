import Quickshell
import Quickshell.Io
import QtQuick

// The lock at session start without the daemon (`at_start` from the state
// cache): wanted() unless the daemon's marker says this Hyprland instance
// was locked at its start already. Without XDG_RUNTIME_DIR or the instance
// there is no marker: wanted at every qs start, like the daemon. Data only.
Scope {
    id: root

    function wanted(): bool {
        const run = Quickshell.env("XDG_RUNTIME_DIR") ?? "";
        const instance = Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? "";
        if (run === "" || instance === "")
            return true;
        // A fresh FileView per look: a reused one keeps its first answer.
        const marker = markerView.createObject(root, {
            path: run + "/spectra/locked-at-start-" + instance
        });
        marker.text();
        const there = marker.loaded;
        marker.destroy();
        return !there;
    }

    Component {
        id: markerView
        FileView {
            blockLoading: true
            printErrors: false
        }
    }
}
