pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../wallpaper"

// The launcher's wallpaper mode, the one wallpaper picker (095, 128):
// the target monitor ("" = all), aiming the Wallpaper module's preview at
// it, the Pictures | Sets tab, applying a picture or a set. The list,
// matcher, preview, sets and sharing rules are the Wallpaper modules'.
// spectra:wallpaper opens the launcher in this mode. Data only, no visuals.
Singleton {
    id: root

    // "" = every monitor, else a monitor name. Starts at the launcher's.
    property string target: ""
    // Enter applied a picture or a set: the preview stays until the daemon
    // shows it.
    property bool applied: false
    // The mode is open (only then does leaving revert a preview).
    property bool active: false

    // The monitors to pick from (a property: the launcher test sets its own).
    property var monitors: Quickshell.screens.map(s => s.name).filter(n => n !== "")
    readonly property var targets: ["", ...monitors]

    // The sets the search leaves (the Sets tab).
    readonly property var sets: WallpaperSets.rank(Launcher.rest)

    function enter(screenName: string): void {
        target = monitors.includes(screenName) ? screenName : "";
        applied = false;
        active = true;
        aim();
        Daemon.send({
            type: "wallpapers"
        });
    }

    // Leaving the mode or closing the launcher: back to what was there.
    function leave(): void {
        if (active && !applied)
            Wallpaper.reset();
        WallpaperSets.saving = false;
        active = false;
    }

    // ↓ / ↑ (the picker's target keys), a click on a chip. A
    // preview moves along to the new target.
    function cycle(step: int): void {
        const i = targets.indexOf(target);
        target = targets[(Math.max(0, i) + step + targets.length) % targets.length];
        aim();
    }

    function pick(name: string): void {
        target = name;
        aim();
    }

    function aim(): void {
        Wallpaper.allMonitors = target === "";
        Wallpaper.screenName = target !== "" ? target : (Launcher.screenName || monitors[0] || "");
    }

    // Ctrl+Tab, a click on the switch: Pictures ↔ Sets, the search cleared.
    function flip(): void {
        WallpaperSets.tab = WallpaperSets.tab === "sets" ? "pictures" : "sets";
        Wallpaper.preview(null);
        WallpaperSets.preview(null);
        Launcher.enterWallpapers();
    }

    function apply(path: string): void {
        if (!path)
            return;
        aim();
        applied = true;
        Wallpaper.apply(path);
        Launcher.hide();
    }

    function applySet(set: var): void {
        if (!set)
            return;
        applied = true;
        WallpaperSets.apply(set);
        Launcher.hide();
    }

    // The picker's global (its name kept for existing binds): the launcher
    // in this mode, or closed when it already is.
    GlobalShortcut {
        appid: "spectra"
        name: "wallpaper"
        description: "Open the launcher's wallpaper picker"
        onPressed: {
            if (Launcher.open && Launcher.mode === "wallpapers") {
                Launcher.hide();
                return;
            }
            if (!Launcher.open)
                Launcher.show();
            Launcher.enterWallpapers();
        }
    }
}
