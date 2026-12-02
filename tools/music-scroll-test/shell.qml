//@ pragma UseQApplication
import Quickshell
import QtQuick
import QtTest
import "shell/core"
import "shell/designs/minimal"
import "shell/modules/music"
import "pages"

// Scroll probe for the music app: the real MusicApp with a large fake
// library (5000 songs, 600 albums, a long Home), synthetic mouse-wheel
// notches (angleDelta 120, as a mouse wheel sends them) and programmatic
// scrolls. Per page it prints one SCROLL line:
//   notch:  px moved by one wheel notch, ms until the view is still
//   spin:   px and ms for 10 notches 30 ms apart (a fast wheel spin)
//   nested: Home only: px the page moved for a notch over a shelf
//   frames: frame times while scrolling 6000 px at 3000 px/s (avg, p95,
//           max ms; frames over 33 ms; paced at 60 Hz on Xvfb, so only
//           long frames show)
//   screen: ms to lay out one new screenful (12 jumps a view high), the
//           delegate cost
// Run through run.sh (isolated: private Xvfb, no D-Bus, no daemon).
ShellRoot {
    id: root

    readonly property var songs: {
        const out = [];
        for (let i = 0; i < 5000; i++)
            out.push({
                kind: "track",
                id: "t" + i,
                title: "Song number " + i,
                artist: "Artist " + (i % 300),
                artist_id: "a" + (i % 300),
                album: "Album " + (i % 600),
                album_id: "al" + (i % 600),
                track: i % 12 + 1,
                disc: 1,
                year: 2000 + i % 25,
                duration: 120 + i % 300,
                cover: FakeMusic.cover(i % 8 + 1),
                starred: i % 17 === 0
            });
        return out;
    }
    readonly property var albums: {
        const out = [];
        for (let i = 0; i < 600; i++)
            out.push({
                kind: "album",
                id: "al" + i,
                name: "Album " + i,
                artist: "Artist " + (i % 300),
                artist_id: "a" + (i % 300),
                year: 2000 + i % 25,
                songs: 10,
                duration: 2500,
                cover: FakeMusic.cover(i % 8 + 1),
                starred: false,
                play_count: i
            });
        return out;
    }
    function paged(all, args) {
        const off = args.offset ?? 0, size = args.size ?? 100;
        return {
            title: null,
            head: null,
            items: all.slice(off, off + size),
            total: all.length,
            more: off + size < all.length,
            index: null
        };
    }
    function source(kind, args) {
        if (kind === "songs")
            return paged(songs, args);
        if (kind === "albums" && !args.genre)
            return paged(albums, args);
        if (kind === "home")
            return {
                title: null,
                head: null,
                items: [],
                total: null,
                more: false,
                index: null
            };
        if (["recent", "newest", "frequent", "starred", "random"].includes(kind) || (kind === "albums" && args.genre))
            return paged(albums, {
                offset: 0,
                size: args.size ?? 60
            });
        return FakeMusic.reply(kind, args);
    }
    // A long Home: shelves, lists and grids, 60 items each.
    readonly property var home: {
        const out = [];
        const kinds = ["recent", "newest", "frequent", "starred", "random"];
        for (let i = 0; i < 10; i++)
            out.push({
                id: "h" + i,
                kind: kinds[i % 5],
                look: i % 3 === 2 ? "grid" : "shelf",
                size: "m",
                rows: i % 3 === 1 ? 2 : 1,
                count: 60
            });
        return out;
    }

    readonly property var pages: [
        {
            name: "home",
            stack: [
                {
                    view: "home"
                }
            ]
        },
        {
            name: "songs",
            stack: [
                {
                    view: "songs"
                }
            ]
        },
        {
            name: "albums",
            stack: [
                {
                    view: "albums"
                }
            ]
        }
    ]
    property int index: -1
    property var page: null

    TestEvent {
        id: ev
    }

    function scroller(): var {
        // The biggest visible vertical view that can scroll down.
        let best = null;
        const walk = it => {
            if (!it || !it.visible)
                return;
            if (it.contentHeight !== undefined && it.flickableDirection !== undefined && it.flow !== GridView.FlowTopToBottom && it.contentHeight > it.height + 10 && it.height > 200) {
                if (!best || it.width * it.height > best.width * best.height)
                    best = it;
            }
            for (const c of it.children)
                walk(c);
        };
        walk(win.app);
        return best;
    }
    function shelf(item: var): var {
        if (!item)
            return null;
        if (item.flow === GridView.FlowTopToBottom && item.visible && item.height > 0)
            return item;
        for (const c of item.children) {
            const s = shelf(c);
            if (s)
                return s;
        }
        if (item.contentItem && item.contentItem !== item)
            for (const c of item.contentItem.children) {
                const s = shelf(c);
                if (s)
                    return s;
            }
        return null;
    }

    // --- a tiny async runner -------------------------------------------------
    property var queue: []
    function then(f): void {
        queue.push(f);
    }
    function step(): void {
        const f = queue.shift();
        if (f)
            f();
    }
    function wait(ms): void {
        then(() => later(ms, step));
    }
    function later(ms, f): void {
        const t = Qt.createQmlObject("import QtQuick; Timer {}", root);
        t.interval = ms;
        t.triggered.connect(() => {
            t.destroy();
            f();
        });
        t.start();
    }

    // Still: not moving and contentY unchanged for 3 frames (5 s at most).
    property var settleView: null
    property real settleY: 0
    property int settleSame: 0
    property real settleStart: 0
    property var settleDone: null
    property var frames: []
    FrameAnimation {
        running: true
        onTriggered: {
            if (root.recording)
                root.frames.push(frameTime * 1000);
            const v = root.settleView;
            if (!v)
                return;
            if (!v.moving && !v.flicking && Math.abs(v.contentY - root.settleY) < 0.5)
                root.settleSame++;
            else
                root.settleSame = 0;
            root.settleY = v.contentY;
            const ms = Date.now() - root.settleStart;
            if (root.settleSame >= 3 || ms > 5000) {
                root.settleView = null;
                const d = root.settleDone;
                root.settleDone = null;
                d(ms);
            }
        }
    }
    property bool recording: false
    function settle(v, start, cb): void {
        settleY = v.contentY;
        settleSame = 0;
        settleStart = start;
        settleDone = cb;
        settleView = v;
    }
    function stats(): string {
        const f = frames.slice().sort((a, b) => a - b);
        if (f.length === 0)
            return "no frames";
        const avg = f.reduce((a, b) => a + b, 0) / f.length;
        const p95 = f[Math.min(f.length - 1, Math.floor(f.length * 0.95))];
        return `avg ${avg.toFixed(1)} p95 ${p95.toFixed(1)} max ${f[f.length - 1].toFixed(1)} over33 ${f.filter(x => x > 33).length}/${f.length}`;
    }

    function wheelAt(item, x, y, notches): void {
        ev.mouseWheel(item, x, y, Qt.NoButton, Qt.NoModifier, 0, -120 * notches, -1);
    }

    function runPage(): void {
        index++;
        if (index >= pages.length) {
            console.log("SCROLL DONE");
            Qt.quit();
            return;
        }
        const pg = pages[index];
        const out = {
            page: pg.name
        };
        win.app.router.stack = pg.stack;
        wait(1500);
        let v = null;
        then(() => {
            v = scroller();
            if (!v) {
                console.log("SCROLL FAIL " + pg.name + ": no vertical view");
                queue = [];
                return runPage();
            }
            out.view = `${String(v).split("(")[0]} content ${Math.round(v.contentHeight)}px decel ${v.flickDeceleration} maxv ${v.maximumFlickVelocity}`;
            v.contentY = v.originY;
            later(300, step);
        });
        then(() => {
            const y0 = v.contentY, t0 = Date.now();
            const p = win.app.mapToItem(v, win.app.width * 0.6, win.app.height * 0.5);
            wheelAt(v, p.x, p.y, 1);
            settle(v, t0, ms => {
                out.notch = `${Math.round(v.contentY - y0)}px ${ms}ms`;
                step();
            });
        });
        // A spin: 10 notches 30 ms apart.
        then(() => {
            const y0 = v.contentY, t0 = Date.now();
            const p = win.app.mapToItem(v, win.app.width * 0.6, win.app.height * 0.5);
            let n = 0;
            const one = () => {
                wheelAt(v, p.x, p.y, 1);
                if (++n < 10)
                    later(30, one);
                else
                    settle(v, t0, ms => {
                        out.spin = `${Math.round(v.contentY - y0)}px ${ms}ms`;
                        step();
                    });
            };
            one();
        });
        // Home: a notch over a shelf.
        then(() => {
            v.contentY = v.originY;
            later(300, step);
        });
        then(() => {
            const s = pg.name === "home" ? shelf(v.contentItem) : null;
            if (!s)
                return step();
            const y0 = v.contentY, x0 = s.contentX, t0 = Date.now();
            wheelAt(s, s.width / 2, s.height / 2, 1);
            settle(v, t0, () => {
                out.nested = `page ${Math.round(v.contentY - y0)}px shelf ${Math.round(s.contentX - x0)}px`;
                v.contentY = v.originY;
                const y1 = v.contentY, x1 = s.contentX;
                ev.mouseWheel(s, s.width / 2, s.height / 2, Qt.NoButton, Qt.ShiftModifier, 0, -120, -1);
                later(600, () => {
                    out.shift = `page ${Math.round(v.contentY - y1)}px shelf ${Math.round(s.contentX - x1)}px`;
                    step();
                });
            });
        });
        // Throughput: 6000 px at 3000 px/s.
        then(() => {
            v.contentY = v.originY;
            later(300, step);
        });
        then(() => {
            frames = [];
            const y0 = v.contentY, t0 = Date.now();
            recording = true;
            const tick = () => {
                const t = Date.now() - t0;
                v.contentY = Math.min(y0 + t * 3, v.originY + v.contentHeight - v.height);
                if (t < 2000)
                    later(0, tick);
                else {
                    recording = false;
                    out.frames = stats();
                    step();
                }
            };
            tick();
        });
        // Delegate cost: ms to lay out one new screenful (12 jumps, synchronous).
        then(() => {
            v.contentY = v.originY;
            later(300, step);
        });
        then(() => {
            const t0 = Date.now();
            let n = 0;
            for (; n < 12; n++) {
                const next = Math.min(v.contentY + v.height, v.originY + v.contentHeight - v.height);
                if (next <= v.contentY)
                    break;
                v.contentY = next;
                if (v.forceLayout)
                    v.forceLayout();
            }
            out.screen = n > 0 ? `${((Date.now() - t0) / n).toFixed(1)}ms x${n}` : "-";
            step();
        });
        then(() => {
            console.log("SCROLL " + JSON.stringify(out));
            runPage();
        });
        step();
    }

    Component.onCompleted: {
        ThemeFile.fake = {
            style: "filled",
            font: "rubik"
        };
        FakeMusic.use({
            layout: {
                window: FakeMusic.layout({
                    home: root.home
                })
            }
        });
        Music.fakeSource = (kind, args) => root.source(kind, args);
        later(500, runPage);
    }

    FloatingWindow {
        implicitWidth: 1400
        implicitHeight: 900
        color: "transparent"

        MusicAppWin {
            id: win
            place: "window"
        }
    }
}
