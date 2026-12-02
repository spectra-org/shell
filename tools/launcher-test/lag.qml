import Quickshell
import Quickshell.Io
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/designs/minimal/wallpaper"
import "shell/modules/launcher"
import "shell/modules/wallpaper"

// Lag probe for the wallpaper strip: the real picker (the launcher's
// wallpaper mode, LauncherPanelContent in ">wall ") and three wallpaper
// layers as Background draws them (WallpaperImage at 2560x1440 each), fed by
// the real daemon (run.sh: temp socket, temp cache, LAG_DIR's pictures).
// Key repeat at 30/s through every picture (Right, isAutoRepeat), twice:
// "cold" right after the daemon started (empty thumbnail cache), "warm" once
// the daemon's thumbnails are all there (or after a pause, without them).
// Prints per pass: key handler ms (avg/max), the 30/s timer's lateness
// (main-thread stalls: avg/p95/max ms), frame intervals (p95/max ms, frames
// over 50 ms), wallpaper layer loads started, ms from the last move to the
// layers showing it, and the share of visible strip cells still blank.
// "LAG ..." lines, then "LAG OK" (a measurement, it fails only when it can't run).
ShellRoot {
    id: root

    readonly property int moves: Wallpaper.list.items.length
    property string phase: "wait"
    property int sent: 0
    property double lastTick: 0
    property double lastMove: 0
    property var handler: []
    property var late: []
    property var frames: []
    property var blanks: []
    property int loads: 0
    property double coldStart: 0

    function stats(a) {
        if (a.length === 0)
            return "-";
        const s = a.slice().sort((x, y) => x - y);
        const avg = s.reduce((x, y) => x + y, 0) / s.length;
        const p95 = s[Math.min(s.length - 1, Math.floor(s.length * 0.95))];
        return "avg " + avg.toFixed(1) + " p95 " + p95.toFixed(1) + " max " + s[s.length - 1].toFixed(1);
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

    function strip(item) {
        if (item.currentPath !== undefined && item.key !== undefined)
            return item;
        for (const c of item.children) {
            const f = strip(c);
            if (f)
                return f;
        }
        return null;
    }

    function listView(item) {
        if (item.orientation !== undefined && item.contentX !== undefined && item.highlightRangeMode !== undefined)
            return item;
        for (const c of item.children) {
            const f = listView(c);
            if (f)
                return f;
        }
        return null;
    }

    function images(item, out) {
        if (item.status !== undefined && item.sourceSize !== undefined && item.fillMode !== undefined)
            out.push(item);
        for (const c of item.children)
            images(c, out);
        return out;
    }

    // Visible cells whose thumbnail is not on screen yet.
    function blankShare() {
        const lv = listView(strip(picker));
        if (!lv)
            return 0;
        let seen = 0, blank = 0;
        for (const cell of lv.contentItem.children) {
            if (cell.x + cell.width < lv.contentX || cell.x > lv.contentX + lv.width || cell.width === 0)
                continue;
            const imgs = images(cell, []);
            if (imgs.length === 0)
                continue;
            seen++;
            if (!imgs.some(i => i.status === Image.Ready && i.visible && i.opacity > 0.5))
                blank++;
        }
        return seen > 0 ? blank / seen : 0;
    }

    function begin(name) {
        phase = name;
        sent = 0;
        handler = [];
        late = [];
        frames = [];
        blanks = [];
        loads = 0;
        cpuStart = cpu();
        lastTick = Date.now();
        Launcher.hide();
        Launcher.open = true;
        Launcher.query = ">wall ";
        keys.start();
    }

    function finish() {
        keys.stop();
        lastMove = Date.now();
        settle.start();
    }

    // The shell's CPU seconds (all its threads: image decoding included),
    // from /proc/self/stat (utime + stime, at 100 ticks a second).
    property real cpuStart: 0
    function cpu(): real {
        stat.reload();
        const f = (stat.text() ?? "").replace(/^.*\) /, "").split(" ");
        return (Number(f[11]) + Number(f[12])) / 100;
    }
    FileView {
        id: stat
        path: "/proc/self/stat"
        blockLoading: true
    }

    function report(settled) {
        console.log("LAG " + phase + " moves " + sent + " | shell cpu s " + (cpu() - cpuStart).toFixed(1) + " | key handler ms " + stats(handler) + " | timer late ms " + stats(late) + " | frame ms " + stats(frames) + " over50 " + frames.filter(f => f > 50).length + " | layer loads " + loads + " | last move to layers ms " + settled + " | blank cells " + (100 * blanks.reduce((x, y) => x + y, 0) / Math.max(1, blanks.length)).toFixed(0) + "%");
    }

    FloatingWindow {
        implicitWidth: 1500
        implicitHeight: 600
        visible: true
        color: "black"

        LauncherPanelContent {
            id: picker
            x: 50
            y: 50
            width: Look.pickerMaxWidth
            shown: Launcher.open
        }

        FrameAnimation {
            running: root.phase === "cold" || root.phase === "warm"
            onTriggered: root.frames.push(frameTime * 1000)
        }
    }

    // Three monitors' wallpaper layers, previewing as Background does.
    Variants {
        model: [0, 1, 2]
        FloatingWindow {
            required property var modelData
            implicitWidth: 640
            implicitHeight: 360
            visible: true
            WallpaperImage {
                id: layer
                anchors.fill: parent
                wp: Wallpaper.previewPath !== null ? {
                    path: Wallpaper.previewPath,
                    fit: "cover"
                } : {
                    path: null,
                    fit: "cover"
                }
                screenSize: Qt.size(2560, 1440)
                Component.onCompleted: root.layers.push(layer)
                onStatusChanged: {
                    if (status === Image.Loading && (root.phase === "cold" || root.phase === "warm"))
                        root.loads++;
                }
            }
        }
    }

    Timer {
        id: keys
        interval: 33
        repeat: true
        onTriggered: {
            const now = Date.now();
            root.late.push(Math.max(0, now - root.lastTick - interval));
            root.lastTick = now;
            const e = {
                key: Qt.Key_Right,
                modifiers: 0,
                isAutoRepeat: true,
                accepted: false
            };
            const t0 = Date.now();
            root.field(picker).keyPressed(e);
            root.handler.push(Date.now() - t0);
            root.blanks.push(root.blankShare());
            if (++root.sent >= root.moves - 1)
                root.finish();
        }
    }

    // After the last move: wait until the layers show the last pick.
    Timer {
        id: settle
        interval: 10
        repeat: true
        onTriggered: {
            const want = Wallpaper.fileUrl(root.strip(picker).currentPath);
            const shown = root.layers.every(l => l.status === Image.Ready && l.source.toString() === want);
            if (shown || Date.now() - root.lastMove > 5000) {
                stop();
                root.report(shown ? Date.now() - root.lastMove : "never");
                root.next();
            }
        }
    }

    property var layers: []

    function next() {
        if (phase === "cold") {
            phase = "fill";
            fill.start();
        } else {
            console.log("LAG OK");
            Qt.exit(0);
        }
    }

    // Between the passes: the daemon's thumbnails (a `thumb` per item).
    Timer {
        id: fill
        interval: 200
        repeat: true
        property int waited: 0
        onTriggered: {
            const items = Wallpaper.list.items;
            const any = items.some(i => i.thumb !== undefined);
            const all = items.every(i => i.thumb !== undefined && i.thumb !== "");
            waited += interval;
            if ((any && all) || (!any && waited >= 2000) || waited > 120000) {
                stop();
                console.log("LAG thumbnails " + (any ? (all ? "all ready" : "incomplete") : "none (no cache)") + " " + ((Date.now() - root.coldStart) / 1000).toFixed(1) + " s after the first open");
                Daemon.send({
                    type: "wallpapers"
                });
                Qt.callLater(() => root.begin("warm"));
            }
        }
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        property int waited: 0
        onTriggered: {
            if (root.phase !== "wait")
                return;
            if (!Daemon.connected) {
                if (++waited > 100) {
                    console.log("LAG FAIL no daemon");
                    Qt.exit(1);
                }
                return;
            }
            if (Wallpaper.list.items.length === 0) {
                if (waited++ === 0)
                    Daemon.send({
                        type: "wallpapers"
                    });
                if (waited > 100) {
                    console.log("LAG FAIL no wallpapers from the daemon");
                    Qt.exit(1);
                }
                return;
            }
            root.coldStart = Date.now();
            root.begin("cold");
        }
    }
}
