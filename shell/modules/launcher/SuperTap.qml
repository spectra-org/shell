import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"

// The SUPER tap: forwards the SUPER_L binds' globals to the daemon, which
// decides (hold time, interrupt, fullscreen rule) and answers
// `launcher_toggle`. Hyprland sends `launcher_tap` only for a bare release:
// another key or click while SUPER was held shadows that bind.
Scope {
    id: root

    signal toggle

    // "down" | "up" | "interrupt"
    function send(event: string): void {
        Daemon.send({
            type: "launcher_tap",
            event: event,
            fullscreen: event === "up" && (Hyprland.focusedMonitor?.activeWorkspace?.hasFullscreen ?? false)
        });
    }

    GlobalShortcut {
        appid: "spectra"
        name: "launcher_tap_down"
        description: "SUPER pressed (the launcher tap's hold time)"
        onPressed: root.send("down")
    }

    GlobalShortcut {
        appid: "spectra"
        name: "launcher_tap"
        description: "SUPER released alone: toggle the launcher"
        onReleased: root.send("up")
    }

    GlobalShortcut {
        appid: "spectra"
        name: "launcher_interrupt"
        description: "Cancel a SUPER tap in progress"
        onPressed: root.send("interrupt")
    }

    Connections {
        target: Daemon
        function onMessage(msg) {
            if (msg.type === "launcher_toggle")
                root.toggle();
        }
    }
}
