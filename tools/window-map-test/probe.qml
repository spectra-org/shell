// The windows that draw nothing at idle map only while shown (148): each
// one (bar popout, notification history drawer, OSD drawer, stats panel,
// widget dock, the retracting dock opened by spectra:dock with open =
// "reserve" and "overlay") is opened and closed three times on a real
// Wayland output.
// Checks: unmapped while closed (and its render thread gone), mapped at
// the open with the slide starting from its first frame (drawn frames
// between closed and open), the slide out drawn to its end before the
// unmap. Prints the trigger -> first frame time.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/designs/minimal/notifications"
import "shell/modules/osd"
import "shell/modules/media"
import "shell/modules/dock"

ShellRoot {
    id: root

    readonly property var screen0: Quickshell.screens[0]
    readonly property string screenName: screen0?.name ?? ""
    property int failures: 0
    property var latencies: []

    function expect(what, ok) {
        if (!ok)
            failures += 1;
        console.log("MAPTEST", ok ? "ok:" : "FAIL:", what);
    }

    // A descendant with the slide: `progress` (0 closed .. 1 open) and `shown`.
    function slideOf(item) {
        for (const c of item.children) {
            if (typeof c.progress === "number" && typeof c.shown === "boolean")
                return c;
            const d = slideOf(c);
            if (d)
                return d;
        }
        return null;
    }

    // The state each piece reads, as the daemon would send it.
    function stateWith(mediaHidden, dock) {
        const widget = Object.assign({}, Media.defaultInfo.widget, {
            place: "dock",
            position: "bottom-right",
            show_idle: true,
            monitors: [root.screenName]
        });
        return {
            osd: Object.assign({}, Osd.defaultInfo, {
                entries: ["brightness"],
                monitor: "all",
                hover: false,
                look: "drawer",
                hide_delay_ms: 600000
            }),
            media: Object.assign({}, Media.defaultInfo, {
                widget: widget,
                hidden: mediaHidden
            }),
            dock: Object.assign({
                separate: "spaced",
                retract: "never",
                stay_open: true,
                open: "reserve"
            }, dock ?? {}),
            roles: {
                main: root.screenName
            }
        };
    }

    // A stand-in for the bar the popout sits beside.
    PanelWindow {
        id: fakeBar
        screen: root.screen0
        anchors {
            left: true
            top: true
            bottom: true
        }
        implicitWidth: 40
        exclusiveZone: 0
        color: "transparent"
    }
    QtObject {
        id: popoutCtl
        property bool shown: false
        property bool pinned: false
        property real anchorY: 300
        function setPopoutHovered(on) {
        }
        function close() {
            shown = false;
        }
    }
    Component {
        id: popoutContent
        Rectangle {
            implicitWidth: 240
            implicitHeight: 160
            color: Theme.surface
        }
    }

    BarPopout {
        id: popout
        screen: root.screen0
        controller: popoutCtl
        barWindow: fakeBar
        atRight: false
        content: popoutContent
        Item {
            id: popoutHook
        }
    }
    HistoryPanel {
        id: history
        screen: root.screen0
        Item {
            id: historyHook
        }
    }
    OsdPanel {
        id: osd
        screen: root.screen0
        screenName: root.screenName
        Item {
            id: osdHook
        }
    }
    StatsPanel {
        id: stats
        screen: root.screen0
        Item {
            id: statsHook
        }
    }
    WidgetDock {
        id: dock
        screen: root.screen0
        edge: "right"
        Item {
            id: dockHook
        }
    }

    // name, window, frame hook, open(on)
    readonly property var pieces: [
        {
            name: "bar popout",
            win: popout,
            hook: popoutHook,
            set: on => popoutCtl.shown = on
        },
        {
            name: "history drawer",
            win: history,
            hook: historyHook,
            set: on => history.wanted = on
        },
        {
            name: "osd drawer",
            win: osd,
            hook: osdHook,
            set: on => Osd.shown = on
        },
        {
            name: "stats panel",
            win: stats,
            hook: statsHook,
            set: on => stats.wanted = on
        },
        {
            name: "widget dock",
            win: dock,
            hook: dockHook,
            windows: 2,
            set: on => Daemon.state = root.stateWith(!on)
        },
        {
            name: "retracting dock",
            win: dock,
            hook: dockHook,
            windows: 2,
            prep: () => Daemon.state = root.stateWith(false, {
                    retract: "main"
                }),
            set: on => Dock.setOpen(root.screenName, on),
            zone: true
        },
        {
            name: "overlay dock",
            win: dock,
            hook: dockHook,
            windows: 2,
            prep: () => Daemon.state = root.stateWith(false, {
                    retract: "main",
                    open: "overlay"
                }),
            set: on => Dock.setOpen(root.screenName, on),
            zone: false
        }
    ]

    // The piece being checked and what its frames showed.
    property var cur: null
    property int curIndex: 0
    property int round: 0
    property string phase: ""
    property real t0: 0
    property real firstFrameMs: -1
    property real firstProgress: -1
    property var frames: []
    property int waited: 0

    function onFrame(piece) {
        if (cur === null || piece !== cur.name || phase === "")
            return;
        const s = root.slideOf(cur.win.contentItem);
        const p = s ? s.progress : -1;
        if (firstFrameMs < 0 && phase === "open") {
            firstFrameMs = Date.now() - t0;
            firstProgress = p;
        }
        frames.push(p);
    }

    Connections {
        target: popoutHook.Window.window
        function onFrameSwapped() {
            root.onFrame("bar popout");
        }
    }
    Connections {
        target: historyHook.Window.window
        function onFrameSwapped() {
            root.onFrame("history drawer");
        }
    }
    Connections {
        target: osdHook.Window.window
        function onFrameSwapped() {
            root.onFrame("osd drawer");
        }
    }
    Connections {
        target: statsHook.Window.window
        function onFrameSwapped() {
            root.onFrame("stats panel");
        }
    }
    Connections {
        target: dockHook.Window.window
        function onFrameSwapped() {
            root.onFrame(root.cur?.win === dock ? root.cur.name : "widget dock");
        }
    }

    // Render threads now (one per mapped window), then `next`.
    property var afterCount: null
    Process {
        id: threads
        command: ["sh", "-c", "grep -c QSGRenderThread /proc/$PPID/task/*/comm | awk -F: '{s+=$2} END {print s}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = root.afterCount;
                root.afterCount = null;
                f(parseInt(this.text.trim()));
            }
        }
    }
    function countThreads(next) {
        afterCount = next;
        threads.running = true;
    }

    property int idleThreads: -1

    function startPiece(i) {
        if (i >= pieces.length) {
            finish();
            return;
        }
        cur = pieces[i];
        curIndex = i;
        round = 0;
        if (cur.prep)
            cur.prep();
        expect(cur.name + ": unmapped while closed", !cur.win.visible);
        openRound();
    }

    function openRound() {
        frames = [];
        firstFrameMs = -1;
        firstProgress = -1;
        waited = 0;
        phase = "open";
        t0 = Date.now();
        cur.set(true);
        if (!cur.win.visible)
            expect(cur.name + ": mapped at the open", false);
        poll.restart();
    }

    function closeRound() {
        const openFrames = frames;
        const mid = openFrames.filter(p => p > 0.02 && p < 0.98).length;
        if (round === 0 && cur.zone !== undefined)
            expect(cur.name + ": open, reserves " + cur.win.zone + " px", (cur.win.zone > 0) === cur.zone);
        if (round === 0) {
            expect(cur.name + ": first frame early in the slide in (progress " + firstProgress.toFixed(2) + ")", firstProgress >= 0 && firstProgress < 0.5);
            expect(cur.name + ": slide in drawn (" + mid + " frames between)", mid >= 3);
        }
        latencies.push(firstFrameMs);
        console.log("MAPTEST", cur.name, "round", round, "first frame", firstFrameMs, "ms");
        frames = [];
        waited = 0;
        phase = "close";
        cur.set(false);
        poll.restart();
    }

    function closed() {
        const mid = frames.filter(p => p > 0.02 && p < 0.98).length;
        if (round === 0)
            expect(cur.name + ": slide out drawn (" + mid + " frames between) before the unmap", mid >= 3);
        phase = "";
        round += 1;
        if (round < 3) {
            openRound();
            return;
        }
        if (idleThreads <= 0) {
            startPiece(curIndex + 1);
            return;
        }
        countThreads(n => {
            expect(cur.name + ": its render thread is gone after the close (" + n + " left, " + root.idleThreads + " at idle)", n === root.idleThreads);
            startPiece(curIndex + 1);
        });
    }

    Timer {
        id: poll
        interval: 10
        repeat: true
        onTriggered: {
            const s = root.slideOf(root.cur.win.contentItem);
            root.waited += interval;
            if (root.phase === "open" && s && s.progress >= 0.999 && root.firstFrameMs >= 0) {
                stop();
                if (root.round > 0 || root.idleThreads <= 0)
                    root.closeRound();
                else
                    root.countThreads(n => {
                        root.expect(root.cur.name + ": open, it has its own render threads (" + n + ")", n === root.idleThreads + (root.cur.windows ?? 1));
                        root.closeRound();
                    });
            } else if (root.phase === "close" && !root.cur.win.visible) {
                stop();
                root.expect(root.cur.name + ": slid all the way out before the unmap", (s ? s.progress : 0) <= 0);
                root.closed();
            } else if (root.waited > 3000) {
                stop();
                root.expect(root.cur.name + ": " + root.phase + " finished in 3 s (progress " + (s ? s.progress : "none") + ", visible " + root.cur.win.visible + ")", false);
                root.phase = "";
                root.startPiece(root.curIndex + 1);
            }
        }
    }

    function finish() {
        const sorted = latencies.filter(v => v >= 0).sort((a, b) => a - b);
        const median = sorted.length ? sorted[Math.floor(sorted.length / 2)] : -1;
        console.log("MAPTEST trigger -> first frame: median", median, "ms, max", sorted.length ? sorted[sorted.length - 1] : -1, "ms over", sorted.length);
        console.log("MAPTEST", failures === 0 ? "OK" : "FAILED (" + failures + ")");
        Qt.exit(failures === 0 ? 0 : 1);
    }

    Timer {
        // Let the windows settle (the dock is hidden: media hidden).
        running: true
        interval: 1500
        onTriggered: root.countThreads(n => {
            root.idleThreads = n;
            // Software rendering has no render thread: no thread checks.
            if (n === 0)
                console.log("MAPTEST no render threads (software rendering): thread checks skipped");
            else
                root.expect("only the stand-in bar is mapped at idle (" + n + " render threads)", n === 1);
            root.startPiece(0);
        })
    }

    Component.onCompleted: {
        Router.pinned = {
            "brightness@1": {
                monitors: [
                    {
                        name: root.screenName,
                        percent: 40
                    }
                ],
                keyboard: {
                    level: 0,
                    max: 0
                }
            }
        };
        Daemon.state = stateWith(true);
    }
}
