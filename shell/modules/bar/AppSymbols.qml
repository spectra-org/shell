// The category table is ported from the Caelestia shell (utils/Icons.qml,
// categoryIcons and getAppCategoryIcon), (c) Caelestia contributors, licensed
// GPL-3.0 like this project (see LICENSE). Changed: no per-app icon rules from
// config, fallback fixed to "terminal".
pragma Singleton

import Quickshell
import QtQuick
import "ownWindows.js" as OwnWindows

// Material Symbols glyph name for an app id, from its desktop entry's
// categories. Data only, no visuals.
Singleton {
    id: root

    // First matching category in this order wins.
    readonly property var categoryIcons: ({
            WebBrowser: "web",
            Printing: "print",
            Security: "security",
            Network: "chat",
            Archiving: "archive",
            Compression: "archive",
            Development: "code",
            IDE: "code",
            TextEditor: "edit_note",
            Audio: "music_note",
            Music: "music_note",
            Player: "music_note",
            Recorder: "mic",
            Game: "sports_esports",
            FileTools: "files",
            FileManager: "files",
            Filesystem: "files",
            FileTransfer: "files",
            Settings: "settings",
            DesktopSettings: "settings",
            HardwareSettings: "settings",
            TerminalEmulator: "terminal",
            ConsoleOnly: "terminal",
            Utility: "build",
            Monitor: "monitor_heart",
            Midi: "graphic_eq",
            Mixer: "graphic_eq",
            AudioVideoEditing: "video_settings",
            AudioVideo: "music_video",
            Video: "videocam",
            Building: "construction",
            Graphics: "photo_library",
            "2DGraphics": "photo_library",
            RasterGraphics: "photo_library",
            TV: "tv",
            System: "host",
            Office: "content_paste"
        })

    // DesktopEntries scans in the background and heuristicLookup is not
    // reactive: reading `applications.values` here makes a binding that
    // calls symbolFor re-run once the entries are loaded or change.
    function symbolFor(appId: string): string {
        void DesktopEntries.applications.values;
        const categories = appId === "" ? null : DesktopEntries.heuristicLookup(appId)?.categories;
        if (categories) {
            for (const key in categoryIcons) {
                if (categories.includes(key))
                    return categoryIcons[key];
            }
        }
        return "terminal";
    }

    // A window's glyph: Spectra's own windows by ownWindows.js (the music
    // app, the home overview, ...; `title` only matters for app id
    // "spectra"), else symbolFor.
    function symbolForWindow(appId: string, title: string): string {
        return OwnWindows.symbol(appId, title) || symbolFor(appId);
    }
}
