import Quickshell
import QtQuick
import "sharepicker/xdph.js" as X
import "sharepicker/picker.js" as P
import "columns_test.js" as ColumnsTest

// Tests for the share picker's list grammar and rules. Run with run.sh.
// Prints "SHARE OK <n>" or "SHARE FAIL ..." lines, then quits.
ShellRoot {
    Component.onCompleted: {
        let n = 0;
        let fails = 0;
        function eq(name, got, want) {
            n++;
            const g = JSON.stringify(got), w = JSON.stringify(want);
            if (g !== w) {
                fails++;
                console.log("SHARE FAIL " + name + ": got " + g + " want " + w);
            }
        }

        // --- xdph.js: the lists as xdph 1.5.0 builds them ---
        eq("outputs", X.outputs("4:DP-1:0:0:3440:1440;4:DP-3:3440:0:2560:1440;"), [
            {
                name: "DP-1",
                x: 0,
                y: 0,
                w: 3440,
                h: 1440
            },
            {
                name: "DP-3",
                x: 3440,
                y: 0,
                w: 2560,
                h: 1440
            }
        ]);
        eq("outputs: separators in a name, negative", X.outputs("5:a:b;c:-10:-5:100:50;").map(o => [o.name, o.x, o.y]), [["a:b;c", -10, -5]]);
        eq("outputs: bad entry ends", X.outputs("4:DP-1:0:0:10:10;9:DP-2;").length, 1);
        eq("outputs: zero size", X.outputs("4:DP-1:0:0:0:10;").length, 0);
        eq("outputs: empty", X.outputs(""), []);
        eq("outputs: undefined", X.outputs(undefined), []);
        eq("windows", X.windows("11[HC>]kitty[HT>]~/x [HE>]94558112345680[HA>]22[HC>]zen[HT>]PR #42 · spectra[HE>]0[HA>]"), [
            {
                handle: 11,
                cls: "kitty",
                title: "~/x ",
                address: "560006b26e50"
            },
            {
                handle: 22,
                cls: "zen",
                title: "PR #42 · spectra",
                address: ""
            }
        ]);
        eq("windows: truncated", X.windows("1[HC>]a[HT>]b[HE>]2[HA>]3[HC>]a[HT>]").length, 1);
        eq("windows: bad handle", X.windows("x[HC>]a[HT>]b[HE>]2[HA>]").length, 0);
        eq("decToHex: beyond 2^53", X.decToHex("18446744073709551615"), "ffffffffffffffff");
        eq("decToHex: 255", X.decToHex("255"), "ff");
        eq("decToHex: 0", X.decToHex("0"), "");
        eq("workspaces", X.workspaces("7[HN>]1:1[HM>]1:4:DP-1[HE>]9[HN>]13:special:music[HM>]2:4:DP-14:DP-3[HE>]"), [
            {
                id: 7,
                name: "1",
                outputs: ["DP-1"]
            },
            {
                id: 9,
                name: "special:music",
                outputs: ["DP-1", "DP-3"]
            }
        ]);
        eq("workspaces: UTF-8 byte lengths", X.workspaces("3[HN>]2:é[HM>]0:[HE>]").map(w => w.name), ["é"]);
        eq("workspaces: a short length fails", X.workspaces("3[HN>]1:é[HM>]0:[HE>]").length, 0);
        eq("workspaces: id 0", X.workspaces("0[HN>]1:1[HM>]0:[HE>]").length, 0);
        eq("workspaces: missing output", X.workspaces("3[HN>]1:1[HM>]2:4:DP-1[HE>]").length, 0);
        eq("workspaces: emoji is 4 bytes", X.workspaces("3[HN>]4:🎮[HM>]0:[HE>]").map(w => w.name), ["🎮"]);

        // --- picker.js ---
        const outs = X.outputs("4:DP-1:0:0:3440:1440;4:DP-3:3440:0:2560:1440;");
        const map = P.mapLayout(outs, 600, 200, 0);
        eq("map: fits the width", map[1].x + map[1].w <= 600 && map[0].x >= 0, true);
        eq("map: side by side", map[0].x + map[0].w <= map[1].x + 1, true);
        eq("map: keeps the ratio", Math.round(map[0].w / map[0].h * 100), Math.round(3440 / 1440 * 100));
        eq("map: empty", P.mapLayout([], 600, 200, 0), []);
        eq("screen order", P.screenOrder([
            {
                x: 3440,
                y: 0
            },
            {
                x: 0,
                y: 0
            }
        ]), [1, 0]);
        eq("move right end", P.move(5, 6, 3, "right"), 5);
        eq("move down", P.move(1, 6, 3, "down"), 4);
        eq("move down to the short last row", P.move(2, 5, 3, "down"), 4);
        eq("move up top", P.move(1, 6, 3, "up"), 1);
        eq("move none", P.move(0, 0, 3, "left"), -1);
        const wins = [
            {
                handle: 1,
                cls: "kitty",
                title: "~",
                address: "a1"
            },
            {
                handle: 2,
                cls: "kitty",
                title: "~",
                address: "a2"
            },
            {
                handle: 3,
                cls: "zen",
                title: "GitHub",
                address: "a3"
            },
            {
                handle: 4,
                cls: "steam",
                title: "Steam",
                address: ""
            }
        ];
        eq("filter by class", P.filter(wins, "ZEN").map(w => w.handle), [3]);
        eq("filter by title", P.filter(wins, "git").map(w => w.handle), [3]);
        eq("filter empty", P.filter(wins, " ").length, 4);
        eq("capturable: unique titles with an address", P.capturable(wins), ["a3"]);
        eq("order: focused workspace first", P.order(wins, {
            a3: {
                wsId: 2,
                focused: true
            },
            a1: {
                wsId: 1,
                focused: false
            },
            a2: {
                wsId: 3,
                focused: false
            }
        }).map(w => w.handle), [3, 1, 2, 4]);
        eq("region clamps", P.region(-10, 5, 50, 500, 100, 100), {
            x: 0,
            y: 5,
            w: 50,
            h: 95
        });
        eq("region backwards drag", P.region(60, 60, 10, 20, 100, 100), {
            x: 10,
            y: 20,
            w: 50,
            h: 40
        });
        eq("region empty", P.region(5, 5, 5, 50, 100, 100), null);
        eq("choice screen", P.choice("screens", outs[0], true), {
            kind: "screen",
            output: "DP-1",
            restore: true
        });
        eq("choice window", P.choice("windows", wins[2], false), {
            kind: "window",
            handle: 3,
            restore: false
        });
        eq("choice workspace", P.choice("workspaces", {
            id: 9,
            name: "3"
        }, false), {
            kind: "workspace",
            id: 9,
            restore: false
        });
        eq("choice region", P.choice("region", {
            output: "DP-3",
            x: 1,
            y: 2,
            w: 3,
            h: 4
        }, true), {
            kind: "region",
            output: "DP-3",
            x: 1,
            y: 2,
            w: 3,
            h: 4,
            restore: true
        });
        eq("share label", P.shareLabel("screens", outs[0]), "Share DP-1");
        const mon = {
            x: 100,
            y: 0,
            w: 200,
            h: 100
        };
        const ws = [
            {
                x: 100,
                y: 0,
                w: 100,
                h: 50,
                cls: "a"
            },
            {
                x: 250,
                y: 50,
                w: 100,
                h: 100,
                cls: "b"
            },
            {
                x: 400,
                y: 0,
                w: 10,
                h: 10,
                cls: "c"
            }
        ];
        eq("mock: fractions, clipped", P.mock(mon, ws).map(m => [m.x, m.y, m.w, m.h, m.cls]), [[0, 0, 0.5, 0.5, "a"], [0.75, 0.5, 0.25, 0.5, "b"]]);
        eq("mock: no output", P.mock(null, ws), []);

        ColumnsTest.run(eq);

        console.log(fails === 0 ? "SHARE OK " + n : "SHARE FAIL " + fails + " of " + n);
        Qt.quit();
    }
}
