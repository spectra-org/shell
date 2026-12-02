.pragma library
.import "sharepicker/columns.js" as C

// Tests for the Workspaces section's columns (138, SPM2). `eq(name, got,
// want)` comes from shell.qml.

function run(eq) {
    // Your desk: DP-2 left, DP-1 main, DP-3 right; xdph lists DP-1 first.
    const outs = [
        {
            name: "DP-1",
            x: 2560,
            y: 0,
            w: 3440,
            h: 1440
        },
        {
            name: "DP-2",
            x: 0,
            y: 0,
            w: 2560,
            h: 1440
        },
        {
            name: "DP-3",
            x: 6000,
            y: 200,
            w: 2560,
            h: 1440
        }
    ];
    const ws = [
        {
            name: "1",
            monitor: "DP-1"
        },
        {
            name: "special:music",
            monitor: "DP-1"
        },
        {
            name: "4",
            monitor: "DP-2"
        },
        {
            name: "2",
            monitor: "DP-1"
        },
        {
            name: "6",
            monitor: "DP-3"
        },
        {
            name: "9",
            monitor: "HDMI-A-1"
        }
    ];
    const L = C.columns(outs, ws);
    eq("columns: by x, y ignored", L.columns.map(c => c.name), ["DP-2", "DP-1", "DP-3"]);
    eq("columns: workspaces in list order", L.columns.map(c => c.items), [[2], [0, 3], [4]]);
    eq("columns: monitor size kept", [L.columns[1].w, L.columns[1].h], [3440, 1440]);
    eq("columns: special and unknown monitor below", L.extra, [1, 5]);
    eq("columns: below is 'Other' with an unknown monitor", L.extraTitle, "Other");
    eq("columns: below is 'Special' with specials only", C.columns(outs, ws.slice(0, 5)).extraTitle, "Special");
    eq("columns: a monitor with none keeps its column", C.columns(outs, [ws[0]]).columns.map(c => c.items.length), [0, 1, 0]);
    eq("columns: no outputs", C.columns([], ws).columns, []);
    eq("columns: no outputs puts all below", C.columns([], ws).extra.length, 6);

    // Widths: 712 px, 12 px gaps, at least 160 each.
    const w = C.widths([2560, 3440, 2560], 712, 12, 160);
    eq("widths: in proportion", w.map(Math.round), [206, 276, 206]);
    eq("widths: fill the row", Math.round(w.reduce((a, b) => a + b, 0) + 24), 712);
    const p = C.widths([1440, 3440, 2560], 712, 12, 160);
    eq("widths: a portrait monitor gets the minimum", Math.round(p[0]), 160);
    eq("widths: the rest share what is left", Math.round(p[0] + p[1] + p[2] + 24), 712);
    eq("widths: the rest stay in proportion", Math.round(p[1] / p[2] * 100), Math.round(3440 / 2560 * 100));
    const many = C.widths([2560, 2560, 2560, 2560, 2560], 712, 12, 160);
    eq("widths: too many: all the minimum (the row scrolls)", many, [160, 160, 160, 160, 160]);
    eq("widths: none", C.widths([], 712, 12, 160), []);

    // Thumbnail height: the monitor's shape.
    eq("thumb: landscape", C.thumbHeight(200, 2560, 1440), 112.5);
    eq("thumb: portrait", C.thumbHeight(144, 1440, 2560), 256);
    eq("thumb: no size", C.thumbHeight(144, 0, 0), 0);

    // Keys: columns DP-2 [2], DP-1 [0, 3], DP-3 [4], below [1, 5].
    eq("step: down in a column", C.step(L, 0, "down"), 3);
    eq("step: down from the bottom goes below", C.step(L, 3, "down"), 1);
    eq("step: up at the top stays", C.step(L, 0, "up"), 0);
    eq("step: right keeps the row where it can", C.step(L, 3, "right"), 4);
    eq("step: left from the first column stays", C.step(L, 2, "left"), 2);
    eq("step: left", C.step(L, 0, "left"), 2);
    eq("step: below, right", C.step(L, 1, "right"), 5);
    eq("step: below, up goes to the column's last", C.step(L, 5, "up"), 3);
    eq("step: below, down stays", C.step(L, 5, "down"), 5);
    const gap = C.columns(outs, [ws[2], ws[4]]);
    eq("step: skips a column with none", C.step(gap, 0, "right"), 1);
    eq("step: unknown index starts at the first", C.step(L, -1, "down"), 2);
    eq("step: nothing", C.step(C.columns(outs, []), 0, "left"), -1);

    eq("reveal: already in view", C.reveal(0, 100, 50, 300, 900), 0);
    eq("reveal: below", C.reveal(0, 400, 50, 300, 900), 150);
    eq("reveal: above", C.reveal(300, 100, 50, 300, 900), 100);
    eq("reveal: a view of 0 stays inside", C.reveal(0, 400, 200, 0, 600), 600);
    eq("reveal: content shorter than the view", C.reveal(50, 400, 200, 700, 600), 0);

    // Where it starts: the workspace shown on the focused monitor.
    const shown = ws.map((x, i) => Object.assign({}, x, {
            shownOn: i === 3 ? "DP-1" : i === 2 ? "DP-2" : ""
        }));
    eq("start: shown on the focused monitor", C.start(L, shown, "DP-1"), 3);
    eq("start: else the first in the columns", C.start(L, shown, "DP-9"), 2);

    // Windows (no names): by monitor, a special workspace's below.
    const wins = [
        {
            cls: "zen",
            monitor: "DP-1",
            special: false,
            shownOn: "DP-1"
        },
        {
            cls: "spectra-music",
            monitor: "DP-1",
            special: true,
            shownOn: ""
        },
        {
            cls: "kitty",
            monitor: "DP-3",
            special: false,
            shownOn: ""
        },
        {
            cls: "steam",
            monitor: "",
            special: false,
            shownOn: ""
        },
        {
            cls: "vesktop",
            monitor: "DP-2",
            special: false,
            shownOn: "DP-2"
        },
        {
            cls: "kitty",
            monitor: "DP-1",
            special: false,
            shownOn: "DP-1"
        }
    ];
    const W = C.columns(outs, wins);
    eq("windows: columns by monitor", W.columns.map(c => c.items), [[4], [0, 5], [2]]);
    eq("windows: special and unknown below", W.extra, [1, 3]);
    eq("windows: below is 'Other' with an unknown monitor", W.extraTitle, "Other");
    eq("windows: below is 'Special' with specials only", C.columns(outs, wins.filter(w => w.monitor !== "")).extraTitle, "Special");
    eq("windows: a special window shown on a monitor still goes below", C.columns(outs, [Object.assign({}, wins[1], {
            shownOn: "DP-1"
        })]).extra, [0]);
    eq("windows: start on the focused monitor's shown workspace", C.start(W, wins, "DP-2"), 4);
    eq("windows: start skips special", C.start(W, wins.map((w, i) => Object.assign({}, w, {
            shownOn: i === 1 || i === 2 ? "DP-3" : w.shownOn
        })), "DP-3"), 2);
    eq("windows: step right from DP-2", C.step(W, 4, "right"), 0);
    eq("windows: step down to the row below", C.step(W, 5, "down"), 1);
    const mons = [
        {
            id: 0,
            name: "DP-1"
        },
        {
            id: 1,
            name: "DP-3"
        }
    ];
    eq("windowMonitor: the workspace's first", C.windowMonitor("DP-1", 1, mons), "DP-1");
    eq("windowMonitor: else by monitor id", C.windowMonitor("", 1, mons), "DP-3");
    eq("windowMonitor: unknown id", C.windowMonitor("", 7, mons), "");
    eq("windowMonitor: no id", C.windowMonitor("", undefined, mons), "");
}
