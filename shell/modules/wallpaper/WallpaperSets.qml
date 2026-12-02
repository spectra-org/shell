pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"

// Wallpaper sets (one picture per monitor, switched together): the
// picker's Sets tab (the launcher's wallpaper mode), its save sheet and the
// keys. Data only, no visuals.
Singleton {
    id: root

    // The picker's tab, "pictures" or "sets"; kept between openings.
    property string tab: "pictures"
    // The save sheet is open.
    property bool saving: false

    readonly property var all: Wallpaper.list.sets ?? []
    // The set applied last: {name, changed: [screens changed by hand]}.
    readonly property var active: Wallpaper.list.set ?? null
    // During a share a set with a private picture is left out, as private
    // pictures are.
    readonly property var items: Wallpaper.hold ? all.filter(s => !s.private) : all

    function rank(q: string): var {
        const t = (q ?? "").trim().toLowerCase();
        return t === "" ? items : items.filter(s => (s.name ?? "").toLowerCase().includes(t));
    }

    // The colour sources a set can name, as the sheet offers them.
    readonly property var seeds: [null, "left-of-main", "main", "right-of-main", "all"]

    // A short name for a seed ("As config" for none).
    function seedLabel(seed: var, screens: int): string {
        switch (seed ?? null) {
        case null:
            return "As config";
        case "all":
            return screens === 3 ? "All three" : "All";
        case "main":
        case "primary":
            return "Main";
        case "left-of-main":
            return "Left";
        case "right-of-main":
            return "Right";
        default:
            return seed;
        }
    }

    function preview(set: var): void {
        if (Wallpaper.hold)
            return;
        Wallpaper.previewSet = set ? {
            name: set.name,
            placed: set.placed ?? {}
        } : null;
    }

    function send(op: string, name: var, seed: var): void {
        Daemon.send({
            type: "wallpaper_sets",
            op: op,
            name: name ?? null,
            seed: seed ?? null
        });
    }

    function apply(set: var): void {
        if (!set)
            return;
        send("apply", set.name, null);
        if (Wallpaper.hold) {
            Wallpaper.reset();
            return;
        }
        preview(set);
        Wallpaper.closeApplied();
    }

    function save(name: string, seed: var): void {
        const n = (name ?? "").trim();
        if (n === "")
            return;
        send("save", n, seed);
        saving = false;
    }

    function remove(name: string): void {
        send("delete", name, null);
    }

    function step(op: string): void {
        send(op, null, null);
    }

    // Each monitor, left to right: {name, width, height}.
    readonly property var screens: Quickshell.screens.slice().sort((a, b) => a.x - b.x).map(s => ({
                name: s.name,
                width: s.width,
                height: s.height
            }))

    // A screen's short label from the monitor roles: Main, Left, Right, or
    // its connector.
    function roleOf(screen: string): string {
        const r = Daemon.state?.roles ?? {};
        if (r.main === screen)
            return "main";
        if (r.left_of_main === screen)
            return "left-of-main";
        if (r.right_of_main === screen)
            return "right-of-main";
        return screen;
    }

    GlobalShortcut {
        appid: "spectra"
        name: "wallpaperSetNext"
        description: "Apply the next wallpaper set"
        onPressed: root.step("next")
    }
    GlobalShortcut {
        appid: "spectra"
        name: "wallpaperSetPrevious"
        description: "Apply the previous wallpaper set"
        onPressed: root.step("previous")
    }
    GlobalShortcut {
        appid: "spectra"
        name: "wallpaperSetRandom"
        description: "Apply a random wallpaper set"
        onPressed: root.step("random")
    }
}
