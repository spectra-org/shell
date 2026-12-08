import Quickshell
import Quickshell.Hyprland
import QtQuick

// The light keys: brightness (`[brightness] keys` picks the screens) and
// the keyboard backlight (XF86KbdBrightnessUp/Down). Need the daemon.
//   osd: the Osd singleton
Scope {
    id: keys

    required property var osd

    GlobalShortcut {
        appid: "spectra"
        name: "brightness_up"
        description: "Raise the brightness of the screens [brightness] keys picks"
        onPressed: keys.osd.brightnessKey(1)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "brightness_down"
        description: "Lower the brightness of the screens [brightness] keys picks"
        onPressed: keys.osd.brightnessKey(-1)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "kbd_brightness_up"
        description: "Raise the keyboard backlight one step"
        onPressed: keys.osd.stepKbd(1)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "kbd_brightness_down"
        description: "Lower the keyboard backlight one step"
        onPressed: keys.osd.stepKbd(-1)
    }
}
