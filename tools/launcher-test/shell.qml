import Quickshell
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/modules/launcher"
import "shell/modules/wallpaper"
import "shell/modules/launcher/modes.js" as Modes

// Tests for the launcher modes (095): the mode parser and command ranking
// (modes.js), then a keyboard probe of the real LauncherPanelContent: the
// wallpaper mode (the picker's strip: a move previews on the target, once
// it rests; Tab and Shift+Tab move, ↑/↓ switch the monitor, Esc reverts,
// Enter applies), the commands'
// countdown (Enter starts, Esc cancels and keeps the launcher, Enter twice
// runs) and the calculator row.
// No daemon (Daemon.send goes nowhere): nothing is run, set or copied.
// Run with run.sh. Prints "LAUNCHER OK <n>" or "LAUNCHER FAIL ..." lines.
ShellRoot {
    id: root

    property int n: 0
    property int fails: 0

    function eq(name, got, want) {
        n++;
        const g = JSON.stringify(got), w = JSON.stringify(want);
        if (g !== w) {
            fails++;
            console.log("LAUNCHER FAIL " + name + ": got " + g + " want " + w);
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

    function key(k, mods) {
        field(content).keyPressed({
            key: k,
            modifiers: mods ?? 0,
            isAutoRepeat: false,
            accepted: false
        });
    }

    FloatingWindow {
        implicitWidth: 700
        implicitHeight: 700
        visible: true

        LauncherPanelContent {
            id: content
            width: 600
            shown: Launcher.open
        }
    }

    function parsing() {
        const p = (q, pre) => Modes.parse(q, pre ?? ">");
        eq("apps", p("fire"), {
            mode: "apps",
            rest: "fire"
        });
        eq("commands", p(">sh"), {
            mode: "commands",
            rest: "sh"
        });
        eq("commands empty", p(">"), {
            mode: "commands",
            rest: ""
        });
        eq("wallpapers", p(">wall mount"), {
            mode: "wallpapers",
            rest: "mount"
        });
        eq("wallpaper word", p(">wallpaper "), {
            mode: "wallpapers",
            rest: ""
        });
        eq("wall without space is a command search", p(">wall"), {
            mode: "commands",
            rest: "wall"
        });
        eq("calc", p("=2+2"), {
            mode: "calc",
            rest: "2+2"
        });
        eq("own prefix", p("/wall x", "/"), {
            mode: "wallpapers",
            rest: "x"
        });
        eq("own prefix, > is apps", p(">x", "/"), {
            mode: "apps",
            rest: ">x"
        });
        eq("enter wallpapers", Modes.wallpapers(">"), ">wall ");
        const cmds = [
            {
                id: "dnd",
                name: "Do not disturb",
                keywords: ["quiet"]
            },
            {
                id: "power.shutdown",
                name: "Shut down",
                keywords: ["poweroff"]
            },
            {
                id: "screenshot",
                name: "Screenshot",
                keywords: []
            }
        ];
        eq("rank all", Modes.rankCommands(cmds, "").map(c => c.id), ["dnd", "power.shutdown", "screenshot"]);
        eq("rank name start", Modes.rankCommands(cmds, "sh").map(c => c.id), ["power.shutdown", "screenshot"]);
        eq("rank word", Modes.rankCommands(cmds, "dis").map(c => c.id), ["dnd"]);
        eq("rank keyword", Modes.rankCommands(cmds, "power").map(c => c.id), ["power.shutdown"]);
        eq("rank contains", Modes.rankCommands(cmds, "shot").map(c => c.id), ["screenshot"]);
        eq("rank none", Modes.rankCommands(cmds, "zzz"), []);
    }

    readonly property string screen: "DP-2"

    function strip(item) {
        if (item.currentPath !== undefined && item.key !== undefined)
            return item;
        for (const c of item.children) {
            const s = strip(c);
            if (s)
                return s;
        }
        return null;
    }

    function wallpapers() {
        LauncherWallpapers.monitors = ["DP-1", "DP-2"];
        Daemon.state = {
            modes: [],
            wallpaper: {
                [screen]: {
                    path: "/w/b.jpg",
                    fit: "cover"
                }
            }
        };
        Wallpaper.list = {
            dir: "/w",
            items: [
                {
                    path: "/w/a.jpg",
                    rel: "x/a.jpg",
                    private: false
                },
                {
                    path: "/w/b.jpg",
                    rel: "b.jpg",
                    private: false
                },
                {
                    path: "/w/c.jpg",
                    rel: "c.jpg",
                    private: false
                }
            ]
        };
        Launcher.screenName = screen;
        Launcher.open = true;
        Launcher.query = ">wall ";
        const s = strip(content);
        eq("mode", Launcher.mode, "wallpapers");
        eq("the strip gets the pictures", Launcher.results.map(r => r.path), ["/w/a.jpg", "/w/b.jpg", "/w/c.jpg"]);
        eq("target starts on the launcher's monitor", LauncherWallpapers.target, screen);
        eq("targets", LauncherWallpapers.targets, ["", "DP-1", "DP-2"]);
        eq("starts on the target's picture", s.currentPath, "/w/b.jpg");
        eq("nothing previewed before a move", Wallpaper.previewPath, null);
        key(Qt.Key_Right);
        eq("right previews c at once (first move)", Wallpaper.previewPath, "/w/c.jpg");
        eq("on this monitor", [Wallpaper.allMonitors, Wallpaper.screenName], [false, screen]);
        key(Qt.Key_Down);
        eq("down: next target (wraps to all)", LauncherWallpapers.target, "");
        eq("the preview follows the target", [Wallpaper.previewPath, Wallpaper.allMonitors], ["/w/c.jpg", true]);
        key(Qt.Key_Down);
        eq("down: DP-1", [LauncherWallpapers.target, Wallpaper.allMonitors, Wallpaper.screenName], ["DP-1", false, "DP-1"]);
        key(Qt.Key_Up);
        eq("up: back to all", LauncherWallpapers.target, "");
        key(Qt.Key_Backtab, Qt.ShiftModifier);
        eq("shift+tab moves back", s.currentPath, "/w/b.jpg");
        key(Qt.Key_Tab);
        eq("tab moves on", s.currentPath, "/w/c.jpg");
        key(Qt.Key_Left);
        key(Qt.Key_Left);
        eq("left twice: a", s.currentPath, "/w/a.jpg");
        eq("a burst previews only its first move until it rests", Wallpaper.previewPath, "/w/c.jpg");
    }

    // 400 ms later (095 round 4: the preview follows once the selection
    // rests Look.pickerPreviewDelay).
    function wallpapersRested() {
        eq("rested: a previewed", Wallpaper.previewPath, "/w/a.jpg");
        key(Qt.Key_Escape);
        eq("esc closes", Launcher.open, false);
        eq("esc reverts the preview", Wallpaper.previewPath, null);

        Launcher.open = true;
        Launcher.query = ">wall ";
        key(Qt.Key_Right);
        key(Qt.Key_Return);
        eq("enter closes", Launcher.open, false);
        eq("enter keeps the pick shown until the daemon has it", [LauncherWallpapers.applied, Wallpaper.previewPath], [true, "/w/c.jpg"]);
        Wallpaper.reset();
    }

    function commands() {
        const c = (id, name, guarded) => ({
                    id: id,
                    name: name,
                    description: "",
                    icon: "x",
                    kind: "run",
                    guarded: guarded,
                    section: "power",
                    keywords: []
                });
        Launcher.info = Object.assign({}, Launcher.defaults, {
            commands: [c("power.suspend", "Suspend", false), c("power.shutdown", "Shut down", true)],
            countdown_s: 2
        });
        Launcher.open = true;
        Launcher.query = ">";
        eq("command rows", Launcher.results.map(r => r.id), ["cmd:power.suspend", "cmd:power.shutdown"]);
        key(Qt.Key_Down);
        key(Qt.Key_Return);
        eq("enter starts the countdown", [LauncherCommands.pendingId, LauncherCommands.leftS, Launcher.open], ["power.shutdown", 2, true]);
        key(Qt.Key_Escape);
        eq("esc cancels, the launcher stays", [LauncherCommands.pendingId, Launcher.open], ["", true]);
        key(Qt.Key_Return);
        key(Qt.Key_Up);
        eq("moving cancels", LauncherCommands.pendingId, "");
        key(Qt.Key_Down);
        key(Qt.Key_Return);
        key(Qt.Key_Return);
        eq("enter twice runs it now and closes", [LauncherCommands.pendingId, Launcher.open], ["", false]);
        Launcher.open = true;
        Launcher.query = ">";
        key(Qt.Key_Down);
        key(Qt.Key_Return);
        Launcher.query = ">s";
        eq("typing cancels", LauncherCommands.pendingId, "");
        Launcher.hide();
    }

    function calculator() {
        Launcher.open = true;
        Launcher.query = "2+2";
        Daemon.message({
            type: "calc",
            expr: "2+2",
            value: "4",
            error: null
        });
        eq("calc row on top", Launcher.results[0]?.name, "= 4");
        Daemon.message({
            type: "calc",
            expr: "old",
            value: "1",
            error: null
        });
        eq("a stale reply is ignored", Launcher.results[0]?.name, "= 4");
        Launcher.query = "=1/0";
        Daemon.message({
            type: "calc",
            expr: "1/0",
            value: null,
            error: "division by zero"
        });
        eq("forced: the error", Launcher.results.map(r => r.name), ["division by zero"]);
        Launcher.query = "firefox";
        Daemon.message({
            type: "calc",
            expr: "firefox",
            value: null,
            error: null
        });
        eq("no row for words", Launcher.results.some(r => r.kind === "calc"), false);
        Launcher.hide();
    }

    // Typing into and out of the wallpaper mode a key at a time (099): the
    // mode and the rows change together, so the strip may briefly see app
    // or command rows; it must take only pictures (no "Unable to assign
    // [undefined] to QString" in the log, run.sh shows those).
    function typing() {
        Launcher.open = true;
        for (const q of ["", ">", ">w", ">wa", ">wal", ">wall", ">wall ", ">wall c", ">wall ", ">wall", ">", "", "2+2", ">wall ", "firefox", ">wall ", ""])
            Launcher.query = q;
        const s = strip(content);
        eq("typing: the strip holds only pictures", s.pictures.every(r => typeof r.path === "string"), true);
        Launcher.hide();
    }

    // Out of the wallpaper mode the strip's list is empty; with index 0
    // forced on it, a width change (the launcher opening) crashed qs in
    // ListView's fixup (StrictlyEnforceRange, a stale current item).
    function emptyStripResize() {
        Launcher.open = true;
        Launcher.query = ">wall ";
        Launcher.query = "";
        const s = strip(content);
        const list = s.children.find(c => c.highlightRangeMode !== undefined);
        eq("empty strip: no current row", list.currentIndex, -1);
        for (const w of [500, 610, 420, 600])
            content.width = w;
        eq("empty strip: survives resizes", content.width, 600);
        Launcher.hide();
    }

    Timer {
        running: true
        interval: 500
        onTriggered: {
            root.parsing();
            root.wallpapers();
            rested.start();
        }
    }

    Timer {
        id: rested
        interval: 400
        onTriggered: {
            root.wallpapersRested();
            root.commands();
            root.calculator();
            root.typing();
            root.emptyStripResize();
            console.log(root.fails === 0 ? "LAUNCHER OK " + root.n : "LAUNCHER FAIL " + root.fails + " of " + root.n);
            Qt.exit(root.fails === 0 ? 0 : 1);
        }
    }
}
