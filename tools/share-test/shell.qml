import Quickshell
import QtQuick
import "sharing/scope.js" as S
import "sharing/frame.js" as F

// Tests for the share indicator's scope rules. Run with run.sh.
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
        const screens = ["DP-1", "DP-2", "DP-3"];
        const dp1 = {
            monitors: ["DP-1"],
            comms: null,
            screens: screens
        };
        const win = {
            monitors: [],
            comms: null,
            screens: screens
        };
        function on(cfg, share) {
            return screens.map(s => S.lookOn(cfg, share, s));
        }

        eq("default chip everywhere", on({}, dp1), ["chip", "chip", "chip"]);
        eq("none", on({
            look: "none"
        }, dp1), ["", "", ""]);
        eq("tab all", on({
            look: "tab",
            monitors: "all"
        }, dp1), ["tab", "tab", "tab"]);
        eq("shared", on({
            look: "chip",
            monitors: "shared"
        }, dp1), ["chip", "", ""]);
        eq("shared, window share: all", on({
            monitors: "shared"
        }, win), ["chip", "chip", "chip"]);
        eq("shared, gone monitor: all", on({
            monitors: "shared"
        }, {
            monitors: ["HDMI-A-1"],
            screens: screens
        }), ["chip", "chip", "chip"]);
        eq("comms", on({
            monitors: "comms"
        }, {
            monitors: ["DP-1"],
            comms: "DP-3",
            screens: screens
        }), ["", "", "chip"]);
        eq("comms unset: all", on({
            monitors: "comms"
        }, dp1), ["chip", "chip", "chip"]);
        eq("comms missing: all", on({
            monitors: "comms"
        }, {
            monitors: [],
            comms: "HDMI-A-1",
            screens: screens
        }), ["chip", "chip", "chip"]);
        eq("list", on({
            look: "bar",
            monitors: ["DP-2", "DP-3"]
        }, dp1), ["", "bar", "bar"]);
        eq("list none connected: all", on({
            monitors: ["HDMI-A-1"]
        }, dp1), ["chip", "chip", "chip"]);

        // The card.
        eq("lines", S.lines({
            monitors: ["DP-1", "DP-2"],
            full: ["DP-1"],
            regions: ["DP-2"],
            workspaces: ["3", "special:magic"],
            windows: ["0x1", "0x2"],
            window: true
        }), [
            {
                icon: "monitor",
                text: "DP-1"
            },
            {
                icon: "crop_free",
                text: "DP-2, a region"
            },
            {
                icon: "workspaces",
                text: "Workspace 3"
            },
            {
                icon: "workspaces",
                text: "Special workspace magic"
            },
            {
                icon: "select_window",
                text: "2 windows"
            }
        ]);
        eq("lines unknown window", S.lines({
            monitors: [],
            window: true
        }), [
            {
                icon: "select_window",
                text: "A window"
            }
        ]);
        eq("lines old daemon", S.lines({
            monitors: ["DP-1"],
            window: false
        }), [
            {
                icon: "monitor",
                text: "DP-1"
            }
        ]);
        eq("lines none", S.lines({
            monitors: [],
            window: false
        }), []);
        eq("lines null", S.lines(null), []);

        // The workspace mark: by name and monitor, never by label.
        const hws = [
            {
                id: 1,
                name: "1",
                monitor: "DP-1"
            },
            {
                id: 11,
                name: "11",
                monitor: "DP-2"
            },
            {
                id: 21,
                name: "21",
                monitor: "DP-3"
            },
            {
                id: -98,
                name: "special:magic",
                monitor: "DP-2"
            }
        ];
        eq("marks owner only", ["DP-1", "DP-2", "DP-3"].map(m => S.marks(["1"], hws, m)), [
            {
                ids: [1],
                specials: []
            },
            {
                ids: [],
                specials: []
            },
            {
                ids: [],
                specials: []
            }
        ]);
        eq("marks second monitor", S.marks(["11"], hws, "DP-2"), {
            ids: [11],
            specials: []
        });
        eq("marks special", S.marks(["special:magic"], hws, "DP-2"), {
            ids: [],
            specials: ["magic"]
        });
        eq("marks special elsewhere", S.marks(["special:magic"], hws, "DP-1"), {
            ids: [],
            specials: []
        });
        eq("marks none", S.marks([], hws, "DP-1"), {
            ids: [],
            specials: []
        });

        // The frame follows what is shared.
        const mon = {
            name: "DP-1",
            id: 0,
            x: 2560,
            y: 0,
            w: 2560,
            h: 1440,
            reserved: [48, 0, 0, 0],
            active: "1",
            special: ""
        };
        const usable = {
            x: 48,
            y: 0,
            w: 2512,
            h: 1440,
            dashed: false
        };
        const on2 = {
            frame: true
        };
        const client = o => Object.assign({
                address: "0x55aa",
                monitor: 0,
                workspace: "1",
                hidden: false,
                at: [2700, 100],
                size: [800, 600]
            }, o);
        eq("frame off", F.frames({
            frame: false
        }, {
            full: ["DP-1"]
        }, mon, [], 0, 3), []);
        eq("frame on by default (round 7)", F.frames({}, {
            full: ["DP-1"]
        }, mon, [], 0, 3).length, 1);
        eq("frame on a 5 px border", F.frames(on2, {
            windows: ["0x55aa"],
            window_looks: {
                "0x55aa": {
                    rounding: 8,
                    power: 2,
                    border: 5
                }
            }
        }, mon, [client({})], 0, 3), [
            {
                x: 135,
                y: 95,
                w: 810,
                h: 610,
                dashed: false,
                radius: 13,
                power: 2,
                line: 5
            }
        ]);
        eq("frame monitor", F.frames(on2, {
            full: ["DP-1"]
        }, mon, [], 0, 3), [usable]);
        eq("frame other monitor", F.frames(on2, {
            full: ["DP-2"]
        }, mon, [], 0, 3), []);
        eq("frame all", F.frames({
            frame: true,
            frame_monitors: "all"
        }, {}, mon, [], 0, 3), [usable]);
        eq("frame region dashed", F.frames(on2, {
            regions: ["DP-1"]
        }, mon, [], 0, 3), [Object.assign({}, usable, {
                dashed: true
            })]);
        eq("frame workspace on top", F.frames(on2, {
            workspaces: ["1"]
        }, mon, [], 0, 3), [usable]);
        eq("frame workspace hidden", F.frames(on2, {
            workspaces: ["2"]
        }, mon, [], 0, 3), []);
        eq("frame special on top", F.frames(on2, {
            workspaces: ["special:magic"]
        }, Object.assign({}, mon, {
            special: "special:magic"
        }), [], 0, 3), [usable]);
        eq("frame workspace under special", F.frames(on2, {
            workspaces: ["1"]
        }, Object.assign({}, mon, {
            special: "special:magic"
        }), [], 0, 3), []);
        eq("frame window, default look", F.frames(on2, {
            windows: ["0x55aa"]
        }, mon, [client({})], 0, 3), [
            {
                x: 137,
                y: 97,
                w: 806,
                h: 606,
                dashed: false,
                radius: 0,
                power: 2,
                line: 3
            }
        ]);
        const looked = {
            windows: ["0x55aa"],
            window_looks: {
                "0x55aa": {
                    rounding: 10,
                    power: 2,
                    border: 2
                }
            }
        };
        eq("frame window round", F.frames(on2, looked, mon, [client({})], 0, 3), [
            {
                x: 137,
                y: 97,
                w: 806,
                h: 606,
                dashed: false,
                radius: 13,
                power: 2,
                line: 3
            }
        ]);
        const squircle = {
            windows: ["55aa"],
            window_looks: {
                "0x55AA": {
                    rounding: 20,
                    power: 4,
                    border: 3
                }
            }
        };
        eq("frame window squircle", F.frames(on2, squircle, mon, [client({})], 0, 3)[0].radius, 23);
        eq("frame window squircle power", F.frames(on2, squircle, mon, [client({})], 0, 3)[0].power, 4);
        eq("frame window square", F.frames(on2, {
            windows: ["0x55aa"],
            window_looks: {
                "0x55aa": {
                    rounding: 0,
                    power: 2,
                    border: 3
                }
            }
        }, mon, [client({})], 0, 3)[0].radius, 0);
        eq("frame window fullscreen", F.frames(on2, looked, mon, [client({
                fullscreen: 2
            })], 0, 3), [
            {
                x: 137,
                y: 97,
                w: 806,
                h: 606,
                dashed: false,
                radius: 0,
                power: 2,
                line: 3
            }
        ]);
        eq("frame window address forms", F.frames(on2, {
            windows: ["55AA"]
        }, mon, [client({})], 0, 3).length, 1);
        eq("frame window other workspace", F.frames(on2, {
            windows: ["0x55aa"]
        }, mon, [client({
                workspace: "2"
            })], 0, 3), []);
        eq("frame window under special", F.frames(on2, {
            windows: ["0x55aa"]
        }, Object.assign({}, mon, {
            special: "special:x"
        }), [client({})], 0, 3), []);
        eq("frame window hidden", F.frames(on2, {
            windows: ["0x55aa"]
        }, mon, [client({
                hidden: true
            })], 0, 3), []);
        eq("frame window other monitor", F.frames(on2, {
            windows: ["0x55aa"]
        }, mon, [client({
                monitor: 1
            })], 0, 3), []);
        eq("frame window not shared", F.frames(on2, {
            windows: ["0x1"]
        }, mon, [client({})], 0, 3), []);
        eq("frame window no geometry", F.frames(on2, {
            windows: ["0x55aa"]
        }, mon, [client({
                at: undefined
            })], 0, 3), []);
        eq("frame unknown window: none", F.frames(on2, {
            windows: [],
            window: true
        }, mon, [client({})], 0, 3), []);
        eq("frame monitor wins over window", F.frames(on2, {
            full: ["DP-1"],
            windows: ["0x55aa"]
        }, mon, [client({})], 0, 3), [usable]);

        console.log(fails === 0 ? "SHARE OK " + n : "SHARE FAIL " + fails + " of " + n);
        Qt.quit();
    }
}
