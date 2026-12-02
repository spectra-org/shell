pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../launcher"
import "../lock"
import "../capture"
import "../osd"

// Caelestia's Hyprland globals as a second name. Data only. Each one
// calls what the matching spectra global calls. Registered only while the
// daemon says [compat] caelestia_shortcuts is on (never without a daemon
// state), and unregistered again when it goes off.
Singleton {
    id: root

    readonly property bool active: Daemon.state?.compat?.caelestia_shortcuts === true

    LazyLoader {
        active: root.active

        Item {
            GlobalShortcut {
                appid: "caelestia"
                name: "launcher"
                description: "Toggle the app launcher"
                onPressed: Launcher.toggle()
            }

            GlobalShortcut {
                appid: "caelestia"
                name: "lock"
                description: "Lock the session"
                onPressed: Lock.lock()
            }

            GlobalShortcut {
                appid: "caelestia"
                name: "screenshot"
                description: "Open the screenshot area picker"
                onPressed: Capture.open(false)
            }

            GlobalShortcut {
                appid: "caelestia"
                name: "brightnessUp"
                description: "Raise the focused monitor's brightness"
                onPressed: Osd.stepBrightness(Hyprland.focusedMonitor?.name, 1)
            }

            GlobalShortcut {
                appid: "caelestia"
                name: "brightnessDown"
                description: "Lower the focused monitor's brightness"
                onPressed: Osd.stepBrightness(Hyprland.focusedMonitor?.name, -1)
            }

            // Caelestia's SUPER-tap cancel; cancels spectra's tap the same way.
            GlobalShortcut {
                appid: "caelestia"
                name: "launcherInterrupt"
                description: "Cancel a SUPER tap in progress"
                onPressed: Launcher.tap("interrupt")
            }
        }
    }
}
