import Quickshell
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/modules/launcher"
import "shell/modules/wallpaper"

// Master's launcher key bindings, to hold on every branch: apps mode uses
// only what master already had, so run.sh can run it against master's tree
// too. Apps mode: Down/Tab/Ctrl+J/Ctrl+N next, Up/Shift+Tab/Ctrl+K/Ctrl+P
// back, Enter launches (and closes), Esc closes. The wallpaper mode (the
// one wallpaper picker): Right/Tab/Ctrl+L/Ctrl+N/Ctrl+J next, Left/
// Shift+Tab/Ctrl+H/Ctrl+P/Ctrl+K back, ↓/↑ switch the target, Enter
// applies, Esc closes; Ctrl+Tab flips Pictures/Sets, Ctrl+S opens the save
// sheet, Enter applies a set (skipped on a tree without sets).
// No daemon: nothing is launched or set. Prints "KEYS OK <n>" or "KEYS FAIL".
ShellRoot {
    id: root

    property int n: 0
    property int fails: 0

    function eq(name, got, want) {
        n++;
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g !== w) {
            fails++;
            console.log("KEYS FAIL " + name + ": got " + g + " want " + w);
        }
    }

    function field(item) {
        if (item.placeholder !== undefined && item.keyPressed !== undefined)
            return item;
        for (const c of item.children) {
            const f = field(c);
            if (f)
                return f;
        }
        return null;
    }

    // A QObject like the real KeyEvent: Qt 6.12 copies a plain JS object passed
    // as a `var` signal argument, so the handler's `accepted = true` was lost.
    Component {
        id: fakeKey

        QtObject {
            property int key
            property int modifiers
            property bool isAutoRepeat: false
            property bool accepted: false
        }
    }

    function key(box, k, mods) {
        const e = fakeKey.createObject(root, {
            key: k,
            modifiers: mods ?? 0
        });
        field(box).keyPressed(e);
        const accepted = e.accepted;
        e.destroy();
        return accepted;
    }

    readonly property var apps: [
        {
            id: "a.desktop",
            name: "A"
        },
        {
            id: "b.desktop",
            name: "B"
        },
        {
            id: "c.desktop",
            name: "C"
        },
        {
            id: "d.desktop",
            name: "D"
        }
    ]
    readonly property var pictures: [
        {
            path: "/w/a.jpg",
            rel: "a.jpg"
        },
        {
            path: "/w/b.jpg",
            rel: "b.jpg"
        },
        {
            path: "/w/c.jpg",
            rel: "c.jpg"
        }
    ]

    FloatingWindow {
        implicitWidth: 1400
        implicitHeight: 800
        visible: true

        LauncherPanelContent {
            id: launcher
            width: 1200
            results: root.apps
            shown: Launcher.open
        }
    }

    function appsMode() {
        const C = Qt.ControlModifier;
        Launcher.open = true;
        eq("starts on the first", launcher.current, 0);
        const steps = [[Qt.Key_Down, 0, 1], [Qt.Key_Tab, 0, 2], [Qt.Key_Backtab, Qt.ShiftModifier, 1], [Qt.Key_J, C, 2], [Qt.Key_N, C, 3], [Qt.Key_N, C, 3], [Qt.Key_K, C, 2], [Qt.Key_P, C, 1], [Qt.Key_Up, 0, 0], [Qt.Key_Up, 0, 0]];
        for (const [k, m, want] of steps) {
            const took = key(launcher, k, m);
            eq("apps key " + k + "/" + m, [launcher.current, took], [want, true]);
        }
        eq("left is the field's", key(launcher, Qt.Key_Left, 0), false);
        eq("right is the field's", key(launcher, Qt.Key_Right, 0), false);
        eq("a letter is the field's", key(launcher, Qt.Key_F, 0), false);
        key(launcher, Qt.Key_Escape);
        eq("esc closes", Launcher.open, false);
        Launcher.open = true;
        key(launcher, Qt.Key_Return);
        eq("enter launches and closes", Launcher.open, false);
    }

    readonly property var moveKeys: [[Qt.Key_Tab, 0, 1], [Qt.Key_Backtab, Qt.ShiftModifier, 0]]
    readonly property var targetKeys: [[Qt.Key_Down, 0], [Qt.Key_Up, 0]]

    // The wallpaper mode's Pictures tab: the strip's moves, Enter applies,
    // Esc closes; ↓/↑ switch the target. Skipped on a tree without modes.
    function launcherStrip() {
        if (Launcher.mode === undefined)
            return;
        const C = Qt.ControlModifier;
        Wallpaper.list = {
            dir: "/w",
            items: root.pictures.map(p => Object.assign({
                    private: false
                }, p))
        };
        LauncherWallpapers.monitors = ["DP-1", "DP-2"];
        launcher.results = root.pictures;
        Launcher.open = true;
        Launcher.query = ">wall ";
        const strip = (function find(item) {
                if (item.currentPath !== undefined && item.key !== undefined)
                    return item;
                for (const c of item.children) {
                    const s = find(c);
                    if (s)
                        return s;
                }
                return null;
            })(launcher);
        eq("strip starts on the first", strip.current, 0);
        const steps = [[Qt.Key_Right, 0, 1], [Qt.Key_Left, 0, 0], ...root.moveKeys, [Qt.Key_L, C, 1], [Qt.Key_H, C, 0], [Qt.Key_N, C, 1], [Qt.Key_J, C, 2], [Qt.Key_P, C, 1], [Qt.Key_K, C, 0]];
        for (const [k, m, want] of steps) {
            const took = key(launcher, k, m);
            eq("launcher strip key " + k + "/" + m, [strip.current, took], [want, true]);
        }
        const before = LauncherWallpapers.target;
        key(launcher, root.targetKeys[0][0], root.targetKeys[0][1]);
        eq("down switches the target", [LauncherWallpapers.target !== before, strip.current], [true, 0]);
        key(launcher, root.targetKeys[1][0], root.targetKeys[1][1]);
        eq("up switches it back", LauncherWallpapers.target, before);
        eq("a letter is the field's", key(launcher, Qt.Key_F, 0), false);
        key(launcher, Qt.Key_Escape);
        eq("esc closes the launcher", Launcher.open, false);
        Launcher.open = true;
        Launcher.query = ">wall ";
        key(launcher, Qt.Key_Right);
        key(launcher, Qt.Key_Return);
        eq("enter applies and closes", [Launcher.open, Wallpaper.previewPath], [false, "/w/b.jpg"]);
        Wallpaper.reset();
    }

    // The Sets tab (128) in the same mode: Ctrl+S opens the save sheet from
    // either tab, Ctrl+Tab flips, the moves and Enter are the strip's.
    function launcherSets() {
        if (LauncherWallpapers.flip === undefined)
            return;
        const C = Qt.ControlModifier;
        Wallpaper.list = Object.assign({}, Wallpaper.listDefault, {
            sets: [
                {
                    name: "A",
                    placed: {
                        "DP-1": "/w/a.jpg"
                    }
                },
                {
                    name: "B",
                    placed: {
                        "DP-1": "/w/b.jpg"
                    }
                }
            ]
        });
        WallpaperSets.tab = "pictures";
        Launcher.open = true;
        Launcher.query = ">wall x";
        eq("ctrl+s on pictures opens the sheet", [key(launcher, Qt.Key_S, C), WallpaperSets.saving], [true, true]);
        WallpaperSets.saving = false;
        eq("ctrl+tab flips to sets", [key(launcher, Qt.Key_Tab, C), WallpaperSets.tab], [true, "sets"]);
        eq("the flip clears the search", Launcher.query, ">wall ");
        const sets = (function find(item) {
                if (item.currentSet !== undefined && item.key !== undefined)
                    return item;
                for (const c of item.children) {
                    const s = find(c);
                    if (s)
                        return s;
                }
                return null;
            })(launcher);
        eq("sets start on the first", sets.currentSet?.name, "A");
        eq("right moves", [key(launcher, Qt.Key_Right), sets.currentSet?.name], [true, "B"]);
        eq("ctrl+s on sets opens the sheet", [key(launcher, Qt.Key_S, C), WallpaperSets.saving], [true, true]);
        WallpaperSets.saving = false;
        eq("a letter is the field's", key(launcher, Qt.Key_F, 0), false);
        key(launcher, Qt.Key_Return);
        eq("enter applies the set and closes", [Launcher.open, LauncherWallpapers.applied, Wallpaper.previewSet?.name], [false, true, "B"]);
        Wallpaper.reset();
        Launcher.open = true;
        Launcher.query = ">wall ";
        key(launcher, Qt.Key_Backtab, C | Qt.ShiftModifier);
        eq("ctrl+shift+tab flips back", WallpaperSets.tab, "pictures");
        key(launcher, Qt.Key_Escape);
        eq("esc closes", Launcher.open, false);
    }

    Timer {
        running: true
        interval: 500
        onTriggered: {
            root.appsMode();
            root.launcherStrip();
            root.launcherSets();
            console.log(root.fails === 0 ? "KEYS OK " + root.n : "KEYS FAIL " + root.fails + " of " + root.n);
            Qt.exit(root.fails === 0 ? 0 : 1);
        }
    }
}
