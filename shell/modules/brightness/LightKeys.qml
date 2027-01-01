pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../contracts" as Contracts

// The light keys, as brightness@1 commands: brightness (`[brightness] keys`
// picks the screens) and the keyboard backlight. Need the daemon.
Singleton {
    id: root

    readonly property Contracts.Brightness light: Contracts.Brightness {}

    function key(steps: int): void {
        light.key(steps, Hyprland.focusedMonitor?.name ?? null);
    }

    // The focused monitor only (Caelestia's globals).
    function stepFocused(steps: int): void {
        const name = Hyprland.focusedMonitor?.name;
        if (name)
            light.step(steps, name);
    }

    GlobalShortcut {
        appid: "spectra"
        name: "brightness_up"
        description: "Raise the brightness of the screens [brightness] keys picks"
        onPressed: root.key(1)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "brightness_down"
        description: "Lower the brightness of the screens [brightness] keys picks"
        onPressed: root.key(-1)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "kbd_brightness_up"
        description: "Raise the keyboard backlight one step"
        onPressed: root.light.stepKeyboard(1)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "kbd_brightness_down"
        description: "Lower the keyboard backlight one step"
        onPressed: root.light.stepKeyboard(-1)
    }
}
