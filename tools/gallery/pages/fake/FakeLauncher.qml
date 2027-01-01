pragma Singleton

import Quickshell
import QtQuick

// Fake launcher results and favourites.
Singleton {
    // Launcher results: coloured squares as app icons (no icon theme
    // here), one without an icon, one with a generic name only.
    function appIcon(c) {
        return "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="72" height="72"><rect width="72" height="72" rx="20" fill="' + c + '"/></svg>');
    }
    readonly property var launcherResults: [
        {
            id: "firefox",
            name: "Firefox",
            comment: "Web browser",
            icon: appIcon("#f5a97f")
        },
        {
            id: "files",
            name: "Files",
            comment: "Access and organize files",
            icon: appIcon("#8aadf4")
        },
        {
            id: "figma",
            name: "Figma",
            comment: "Collaborative interface design tool",
            icon: appIcon("#c6a0f6")
        },
        {
            id: "flatseal",
            name: "Flatseal",
            comment: "Manage Flatpak permissions",
            icon: appIcon("#8bd5ca")
        },
        {
            id: "freecad",
            name: "FreeCAD",
            comment: "Feature based parametric modeler",
            icon: appIcon("#eed49f")
        },
        {
            id: "foot",
            name: "foot",
            comment: "Fast, lightweight and minimalistic Wayland terminal emulator, with a description long enough to be elided",
            icon: appIcon("#a6da95")
        },
        {
            id: "font-viewer",
            name: "Fonts",
            comment: "",
            genericName: "Font Viewer",
            icon: ""
        },
        {
            id: "feh",
            name: "feh",
            comment: "Image viewer",
            icon: appIcon("#ed8796")
        },
        {
            id: "fractal",
            name: "Fractal",
            comment: "Chat on Matrix",
            icon: appIcon("#91d7e3")
        }
    ]
    readonly property var launcherFavourites: new Set(["firefox", "foot"])
}
