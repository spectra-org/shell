//@ pragma UseQApplication
import Quickshell
import QtQuick
import QtTest
import "shell/core"
import "shell/designs/minimal"
import "shell/designs/minimal/notifications"
import "pages"

// Scroll probe for the shell's own lists (the music app has
// tools/music-scroll-test). Loads real pieces with long fake data and sends
// synthetic mouse-wheel notches (angleDelta 120). Per target and mode it
// prints one SCROLL line:
//   notch: px moved by one wheel notch, ms until the view is still
//   spin:  px and ms for 10 notches 30 ms apart (a fast wheel spin)
// Modes: "qt" turns the view's WheelScroll off and puts back Qt's flick
// numbers (2500 px/s, 1500 px/s²): what a bare view does;
// "wheel" is the view as built. Add a target: a Component below plus an
// entry in `targets`.
// Run through run.sh (isolated: private Xvfb, no D-Bus, no daemon).
ShellRoot {
    id: root

    // 300 notifications from 6 apps over two days.
    readonly property var history: {
        const apps = ["Vesktop", "Signal", "Firefox", "Nextcloud", "System", "Thunderbird"];
        const now = Math.floor(Date.now() / 1000);
        const out = [];
        for (let i = 0; i < 300; i++)
            out.push({
                id: 1000 - i,
                app: apps[i % 6],
                summary: "Message " + i,
                body: "Line of body text number " + i + ", long enough to wrap once in the panel.",
                time: now - i * 400,
                urgency: "normal",
                category: "",
                desktop_entry: apps[i % 6].toLowerCase(),
                image: "",
                icon: "",
                actions: []
            });
        return out;
    }

    readonly property var targets: [
        {
            name: "history-timeline",
            comp: historyTimeline
        },
        {
            name: "history-cards",
            comp: historyCards
        },
        {
            name: "history-stacks",
            comp: historyStacks
        },
        {
            name: "history-caelestia",
            comp: historyCaelestia
        }
    ]
    readonly property var modes: ["qt", "wheel"]
    property int index: -1

    Component {
        id: historyTimeline
        HistoryPanelContent {
            width: Look.historyWidth
            height: 900
            look: "timeline"
            history: root.history
            serving: true
            dnd: false
        }
    }
    Component {
        id: historyCards
        HistoryCards {
            width: Look.historyWidth
            height: 900
            few: 1000
            openFirst: 1000
            history: root.history
            serving: true
            dnd: false
        }
    }
    Component {
        id: historyStacks
        HistoryStacks {
            fanned: ({
                    Vesktop: true,
                    Signal: true,
                    Firefox: true,
                    Nextcloud: true,
                    System: true,
                    Thunderbird: true
                })
            width: Look.historyWidth
            height: 900
            player: null
            history: root.history
            serving: true
            dnd: false
        }
    }
    Component {
        id: historyCaelestia
        HistoryCaelestia {
            open: ({
                    Vesktop: true,
                    Signal: true,
                    Firefox: true,
                    Nextcloud: true,
                    System: true,
                    Thunderbird: true
                })
            width: Look.historyWidth
            height: 900
            history: root.history
            serving: true
            dnd: false
        }
    }

    TestEvent {
        id: ev
    }

    // The biggest vertical view that can scroll.
    function scroller(item): var {
        let best = null;
        const walk = it => {
            if (!it || !it.visible)
                return;
            if (it.contentHeight !== undefined && it.flickableDirection !== undefined && it.contentHeight > it.height + 10 && it.height > 200)
                if (!best || it.width * it.height > best.width * best.height)
                    best = it;
            for (const c of it.children)
                walk(c);
        };
        walk(item);
        return best;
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
    FrameAnimation {
        running: true
        onTriggered: {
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
    function settle(v, start, cb): void {
        settleY = v.contentY;
        settleSame = 0;
        settleStart = start;
        settleDone = cb;
        settleView = v;
    }

    function wheel(v): void {
        ev.mouseWheel(v, v.width / 2, v.height / 2, Qt.NoButton, Qt.NoModifier, 0, -120, -1);
    }

    function runNext(): void {
        index++;
        if (index >= targets.length * modes.length) {
            console.log("SCROLL DONE");
            Qt.quit();
            return;
        }
        const t = targets[Math.floor(index / modes.length)];
        const mode = modes[index % modes.length];
        const out = {
            target: t.name,
            mode: mode
        };
        const item = t.comp.createObject(stage);
        let v = null;
        then(() => later(800, step));
        then(() => {
            v = scroller(item);
            if (!v) {
                console.log("SCROLL FAIL " + t.name + ": no vertical view");
                item.destroy();
                queue = [];
                return runNext();
            }
            if (mode === "qt") {
                if (v.wheel)
                    v.wheel.enabled = false;
                v.maximumFlickVelocity = 2500;
                v.flickDeceleration = 1500;
            }
            out.content = Math.round(v.contentHeight);
            v.contentY = v.originY;
            later(300, step);
        });
        then(() => {
            const y0 = v.contentY, t0 = Date.now();
            wheel(v);
            settle(v, t0, ms => {
                out.notch = `${Math.round(v.contentY - y0)}px ${ms}ms`;
                step();
            });
        });
        then(() => {
            v.contentY = v.originY;
            later(300, step);
        });
        then(() => {
            const y0 = v.contentY, t0 = Date.now();
            let n = 0;
            const one = () => {
                wheel(v);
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
        then(() => {
            console.log("SCROLL " + JSON.stringify(out));
            item.destroy();
            later(100, runNext);
        });
        step();
    }

    Component.onCompleted: {
        ThemeFile.fake = {
            style: "filled",
            font: "rubik"
        };
        later(500, runNext);
    }

    FloatingWindow {
        implicitWidth: 600
        implicitHeight: 1000
        color: "transparent"

        Item {
            id: stage
            anchors.fill: parent
        }
    }
}
