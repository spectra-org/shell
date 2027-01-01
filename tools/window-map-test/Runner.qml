import Quickshell
import Quickshell.Io
import QtQuick

// Opens and closes each piece three times, reading its frames (onFrame), and
// exits with the verdict. A piece: {name, win, hook, set(on)}, and `prep`,
// `windows`, `zone` where needed.
Scope {
    id: runner

    required property var pieces
    property int failures: 0
    property var latencies: []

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

    function expect(what, ok) {
        if (!ok)
            failures += 1;
        console.log("MAPTEST", ok ? "ok:" : "FAIL:", what);
    }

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
        const s = runner.slideOf(cur.win.contentItem);
        const p = s ? s.progress : -1;
        if (firstFrameMs < 0 && phase === "open") {
            firstFrameMs = Date.now() - t0;
            firstProgress = p;
        }
        frames.push(p);
    }

    // Render threads now (one per mapped window), then `next`.
    property var afterCount: null
    Process {
        id: threads
        command: ["sh", "-c", "grep -c QSGRenderThread /proc/$PPID/task/*/comm | awk -F: '{s+=$2} END {print s}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = runner.afterCount;
                runner.afterCount = null;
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
            expect(cur.name + ": its render thread is gone after the close (" + n + " left, " + runner.idleThreads + " at idle)", n === runner.idleThreads);
            startPiece(curIndex + 1);
        });
    }

    Timer {
        id: poll
        interval: 10
        repeat: true
        onTriggered: {
            const s = runner.slideOf(runner.cur.win.contentItem);
            runner.waited += interval;
            if (runner.phase === "open" && s && s.progress >= 0.999 && runner.firstFrameMs >= 0) {
                stop();
                if (runner.round > 0 || runner.idleThreads <= 0)
                    runner.closeRound();
                else
                    runner.countThreads(n => {
                        runner.expect(runner.cur.name + ": open, it has its own render threads (" + n + ")", n === runner.idleThreads + (runner.cur.windows ?? 1));
                        runner.closeRound();
                    });
            } else if (runner.phase === "close" && !runner.cur.win.visible) {
                stop();
                runner.expect(runner.cur.name + ": slid all the way out before the unmap", (s ? s.progress : 0) <= 0);
                runner.closed();
            } else if (runner.waited > 3000) {
                stop();
                runner.expect(runner.cur.name + ": " + runner.phase + " finished in 3 s (progress " + (s ? s.progress : "none") + ", visible " + runner.cur.win.visible + ")", false);
                runner.phase = "";
                runner.startPiece(runner.curIndex + 1);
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
        onTriggered: runner.countThreads(n => {
            runner.idleThreads = n;
            // Software rendering has no render thread: no thread checks.
            if (n === 0)
                console.log("MAPTEST no render threads (software rendering): thread checks skipped");
            else
                runner.expect("only the stand-in bar is mapped at idle (" + n + " render threads)", n === 1);
            runner.startPiece(0);
        })
    }
}
