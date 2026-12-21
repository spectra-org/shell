import Quickshell
import QtQuick
import "placement.js" as P

// Tests for the pure placement rules. Run with run.sh (it copies
// shell/modules/placement/placement.js next to this file; qs only loads
// files under the config dir). Prints
// "PLACEMENT OK <n>" or "PLACEMENT FAIL ..." lines, then quits.
ShellRoot {
    Component.onCompleted: {
        let n = 0;
        let fails = 0;
        function eq(name, got, want) {
            n++;
            const canon = o => JSON.stringify(o, (k, v) => v && typeof v === "object" && !Array.isArray(v) ? Object.keys(v).sort().reduce((a, key) => (a[key] = v[key], a), {}) : v);
            const g = canon(got), w = canon(want);
            if (g !== w) {
                fails++;
                console.log("PLACEMENT FAIL " + name + ": got " + g + " want " + w);
            }
        }
        // Three 2560x1440 monitors, left to right: DP-2, DP-1, DP-3; a 48 px
        // bar on the left of each.
        function mon(name, x, wins, special) {
            return {
                name: name,
                x: x,
                y: 0,
                w: 2560,
                h: 1440,
                reserved: [48, 0, 0, 0],
                special: !!special,
                windows: wins || []
            };
        }
        function wd(id, home, spot, extra) {
            return Object.assign({
                id: id,
                group: id,
                home: home,
                spot: spot,
                w: 360,
                h: 200,
                margin: 24,
                follow: "covered",
                candidates: []
            }, extra || {});
        }
        const full = x => ({
                    x: x + 48,
                    y: 0,
                    w: 2512,
                    h: 1440
                });
        const left = x => ({
                    x: x + 48,
                    y: 0,
                    w: 1000,
                    h: 1440
                });   // left half only
        const tr = x => ({
                    x: x + 2000,
                    y: 0,
                    w: 560,
                    h: 400
                });    // over the top-right corner

        // Geometry: the card keeps margin to the usable edges.
        const m = mon("A", 0);
        eq("card top-right", P.cardRect(m, "top-right", 360, 200, 24), {
            x: 2176,
            y: 24,
            w: 360,
            h: 200
        });
        eq("card bottom-left", P.cardRect(m, "bottom-left", 360, 200, 24), {
            x: 72,
            y: 1216,
            w: 360,
            h: 200
        });
        eq("card center", P.cardRect(m, "center", 360, 200, 24), {
            x: 1124,
            y: 620,
            w: 360,
            h: 200
        });
        // The big clock: against the whole monitor (the bar's zone ignored),
        // its left at the lock's inset.
        eq("card full at the lock's inset", P.cardRect(m, "center", 516, 351, 24, {
            full: true,
            atX: 0.086
        }), {
            x: 220,
            y: 544.5,
            w: 516,
            h: 351
        });
        eq("card full centred", P.cardRect(m, "center", 360, 200, 24, {
            full: true
        }), {
            x: 1100,
            y: 620,
            w: 360,
            h: 200
        });
        eq("area", P.area(m, "top-right", wd("a", "A", "top-right")), {
            x: 2152,
            y: 0,
            w: 408,
            h: 248
        });

        const mons = (a, b, c) => [mon("DP-1", 0, a), mon("DP-2", -2560, b), mon("DP-3", 2560, c)];

        // Free: stays home.
        eq("free", P.place([wd("w", "DP-1", "top-right")], mons()), {
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });
        // A window elsewhere on the monitor: covered stays, busy moves.
        eq("covered stays", P.place([wd("w", "DP-1", "top-right")], mons([left(0)])), {
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });
        eq("busy moves", P.place([wd("w", "DP-1", "top-right", {
                follow: "busy"
            })], mons([left(0)])), {
            w: {
                monitor: "DP-2",
                spot: "top-right"
            }
        });
        // The big clock (163): centred, busy. A window on its monitor sends
        // it to the centre of the first free one; free again, it is home.
        const bigClock = () => wd("clock", "DP-3", "center", {
                w: 1100,
                h: 560,
                follow: "busy"
            });
        eq("clock moves to a free centre", P.place([bigClock()], mons([], [left(-2560)], [left(2560)])), {
            clock: {
                monitor: "DP-1",
                spot: "center"
            }
        });
        eq("clock back home", P.place([bigClock()], mons([left(0)]), {
            clock: {
                monitor: "DP-1",
                spot: "center"
            }
        }), {
            clock: {
                monitor: "DP-3",
                spot: "center"
            }
        });
        // Covered: same spot on the next monitor, left to right (DP-2 is leftmost).
        eq("next monitor", P.place([wd("w", "DP-1", "top-right")], mons([tr(0)])), {
            w: {
                monitor: "DP-2",
                spot: "top-right"
            }
        });
        eq("next monitor skips covered", P.place([wd("w", "DP-1", "top-right")], mons([tr(0)], [tr(-2560)])), {
            w: {
                monitor: "DP-3",
                spot: "top-right"
            }
        });
        // Same spot taken everywhere: other corners, home monitor first.
        eq("other corner home", P.place([wd("w", "DP-1", "top-right")], mons([tr(0)], [tr(-2560)], [tr(2560)])), {
            w: {
                monitor: "DP-1",
                spot: "top-left"
            }
        });
        // Everything covered: home.
        eq("none free", P.place([wd("w", "DP-1", "top-right")], mons([full(0)], [full(-2560)], [full(2560)])), {
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });
        // None free, but it was moved before: it stays where it last was.
        const allFull = mons([full(0)], [full(-2560)], [full(2560)]);
        eq("none free stays", P.place([wd("w", "DP-1", "top-right")], allFull, {
            w: {
                monitor: "DP-3",
                spot: "bottom-left"
            }
        }), {
            w: {
                monitor: "DP-3",
                spot: "bottom-left"
            }
        });
        // Its last monitor is gone: home.
        eq("none free, last gone", P.place([wd("w", "DP-1", "top-right")], allFull, {
            w: {
                monitor: "HDMI-A-1",
                spot: "top-right"
            }
        }), {
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });
        // Something is free again: the normal order, not the last place.
        eq("free again", P.place([wd("w", "DP-1", "top-right")], mons([full(0)], [], [full(2560)]), {
            w: {
                monitor: "DP-3",
                spot: "bottom-left"
            }
        }), {
            w: {
                monitor: "DP-2",
                spot: "top-right"
            }
        });
        eq("home free again", P.place([wd("w", "DP-1", "top-right")], mons(), {
            w: {
                monitor: "DP-3",
                spot: "bottom-left"
            }
        }), {
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });
        // Its last spot was taken by another widget meanwhile: home.
        eq("last spot taken", P.place([wd("a", "DP-3", "bottom-left", {
                follow: "off"
            }), wd("w", "DP-1", "top-right")], allFull, {
            w: {
                monitor: "DP-3",
                spot: "bottom-left"
            }
        }), {
            a: {
                monitor: "DP-3",
                spot: "bottom-left"
            },
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });
        // Off: never moves.
        eq("off", P.place([wd("w", "DP-1", "top-right", {
                follow: "off"
            })], mons([full(0)])), {
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });
        // follow_monitors limits and orders the candidates.
        eq("candidates", P.place([wd("w", "DP-1", "top-right", {
                candidates: ["DP-3"]
            })], mons([full(0)])), {
            w: {
                monitor: "DP-3",
                spot: "top-right"
            }
        });
        eq("candidates only", P.place([wd("w", "DP-1", "top-right", {
                candidates: ["DP-3"]
            })], mons([full(0)], [], [full(2560)])), {
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });
        eq("unknown candidate", P.place([wd("w", "DP-1", "top-right", {
                candidates: ["HDMI-A-1"]
            })], mons([full(0)])), {
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });
        // A special workspace covers its monitor.
        const sp = mons([], [], []);
        sp[0].special = true;
        eq("special", P.place([wd("w", "DP-1", "top-right")], sp), {
            w: {
                monitor: "DP-2",
                spot: "top-right"
            }
        });
        // A spot taken by an earlier-placed widget: a widget that stays home
        // keeps its spot; the mover takes the next.
        const two = P.place([wd("media", "DP-2", "top-right"), wd("weather", "DP-1", "top-right")], mons([tr(0)]));
        eq("taken by widget", two, {
            media: {
                monitor: "DP-2",
                spot: "top-right"
            },
            weather: {
                monitor: "DP-3",
                spot: "top-right"
            }
        });
        // Same group never shares a monitor.
        const g = P.place([wd("m:DP-1", "DP-1", "top-right", {
                group: "m"
            }), wd("m:DP-2", "DP-2", "top-right", {
                group: "m"
            })], mons([tr(0)]));
        eq("group", g, {
            "m:DP-1": {
                monitor: "DP-3",
                spot: "top-right"
            },
            "m:DP-2": {
                monitor: "DP-2",
                spot: "top-right"
            }
        });
        // Center: tries the four corners after the same spot everywhere.
        eq("center", P.place([wd("w", "DP-1", "center", {
                candidates: ["DP-1"]
            })], [mon("DP-1", 0, [
                {
                    x: 900,
                    y: 500,
                    w: 800,
                    h: 400
                }
            ])]), {
            w: {
                monitor: "DP-1",
                spot: "top-left"
            }
        });
        // Reserved space moves the area: a window only over the bar strip
        // does not cover a left spot... but one just inside does.
        eq("reserved", P.place([wd("w", "DP-1", "top-left", {
                candidates: ["DP-1"]
            })], [mon("DP-1", 0, [
                {
                    x: 0,
                    y: 0,
                    w: 40,
                    h: 1440
                }
            ])]), {
            w: {
                monitor: "DP-1",
                spot: "top-left"
            }
        });
        eq("reserved inside", P.place([wd("w", "DP-1", "top-left", {
                candidates: ["DP-1"]
            })], [mon("DP-1", 0, [
                {
                    x: 0,
                    y: 0,
                    w: 60,
                    h: 1440
                }
            ])]), {
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });

        // A moved widget stays where it is while that is free (056's order
        // only for one that must move), and goes home once home is free.
        const one = wins => [mon("DP-1", 0, wins)];
        const right = {
            x: 1300,
            y: 0,
            w: 1260,
            h: 1440
        };
        const solo = (id, spot) => wd(id, "DP-1", spot, {
                candidates: ["DP-1"]
            });
        eq("moved stays where it is", P.place([solo("w", "top-right")], one([right]), {
            w: {
                monitor: "DP-1",
                spot: "bottom-left"
            }
        }), {
            w: {
                monitor: "DP-1",
                spot: "bottom-left"
            }
        });
        eq("moved goes home once free", P.place([solo("w", "top-right")], one([]), {
            w: {
                monitor: "DP-1",
                spot: "bottom-left"
            }
        }), {
            w: {
                monitor: "DP-1",
                spot: "top-right"
            }
        });
        // a sits at top-left (its home bottom-right covered); b's home gets
        // covered: b looks elsewhere, a is not pushed away.
        eq("one mover never pushes another", P.place([solo("a", "bottom-right"), solo("b", "top-right")], one([right]), {
            a: {
                monitor: "DP-1",
                spot: "top-left"
            }
        }), {
            a: {
                monitor: "DP-1",
                spot: "top-left"
            },
            b: {
                monitor: "DP-1",
                spot: "bottom-left"
            }
        });

        // A window dragged over four widgets on DP-1 (DP-2 free beside it),
        // committed at every step: a widget leaves its place only when that
        // is covered, or to go home.
        {
            const four = [wd("calendar", "DP-1", "top-left", {
                    w: 520,
                    h: 420
                }), wd("weather", "DP-1", "top-right"), wd("media", "DP-1", "bottom-right"), wd("home", "DP-1", "bottom-left")];
            const path = [];
            for (let x = 0; x <= 1700; x += 100)
                path.push([x, 0]);
            for (let y = 0; y <= 900; y += 100)
                path.push([1700, y]);
            for (let x = 1700; x >= 0; x -= 100)
                path.push([x, 900]);
            let prev = null;
            let bad = [];
            let moves = 0;
            for (const [x, y] of path) {
                const ms = [mon("DP-1", 0, [
                        {
                            x: 48 + x,
                            y: y,
                            w: 900,
                            h: 600
                        }
                    ]), mon("DP-2", 2560, [])];
                const got = P.place(four, ms, prev);
                for (const w of four) {
                    const p = prev && prev[w.id];
                    const g = got[w.id];
                    if (!p || (p.monitor === g.monitor && p.spot === g.spot))
                        continue;
                    moves++;
                    const home = g.monitor === w.home && g.spot === w.spot;
                    const pm = ms.find(m => m.name === p.monitor);
                    if (!home && !P.covered(pm, p.spot, w))
                        bad.push(w.id + "@" + x + "," + y);
                }
                prev = got;
            }
            eq("drag: no move from a free place", bad, []);
            eq("drag: moves", moves, 6);
        }

        // A drag: the same windows and sizes, only positions changed.
        const at = (x, y, w) => [mon("DP-1", 0, [
                    {
                        x: x,
                        y: y,
                        w: w || 800,
                        h: 600
                    }
                ])];
        eq("only moved", P.onlyMoved(at(0, 0), at(100, 40)), true);
        eq("resized is not a move", P.onlyMoved(at(0, 0), at(0, 0, 900)), false);
        eq("a new window is not a move", P.onlyMoved(at(0, 0), [mon("DP-1", 0, [])]), false);
        eq("no change is not a move", P.onlyMoved(at(0, 0), at(0, 0)), false);
        console.log(fails === 0 ? "PLACEMENT OK " + n : "PLACEMENT FAIL " + fails + " of " + n);
        Qt.exit(fails === 0 ? 0 : 1);
    }
}
