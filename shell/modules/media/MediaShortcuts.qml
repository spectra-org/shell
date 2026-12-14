import Quickshell
import Quickshell.Hyprland

// The media keys' global shortcuts (appid "spectra").
Scope {
    id: keys

    // The Media singleton: its controls.
    required property var media

    GlobalShortcut {
        appid: "spectra"
        name: "media_toggle"
        description: "Play or pause the active player"
        onPressed: keys.media.toggle()
    }

    GlobalShortcut {
        appid: "spectra"
        name: "media_next"
        description: "Next track"
        onPressed: keys.media.next()
    }

    GlobalShortcut {
        appid: "spectra"
        name: "media_prev"
        description: "Previous track"
        onPressed: keys.media.previous()
    }

    GlobalShortcut {
        appid: "spectra"
        name: "media_stop"
        description: "Stop the active player"
        onPressed: keys.media.stop()
    }
}
