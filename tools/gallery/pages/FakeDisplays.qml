pragma Singleton

import QtQuick

// Fake display settings (182) in the shape of state.displays: the
// mockup's desk of three (an ultrawide between two QHD 27s, made-up
// serials) and a laptop with a projector. Gallery only.
//   desk(more), laptop(more): the part, `more` laid over it
//   mirrored(): the desk with 3 showing 2
QtObject {
    function mode(w, h, hz) {
        return {
            width: w,
            height: h,
            refresh: hz
        };
    }
    function out(n, conn, model, serial, w, h, hz, x, more) {
        const now = Object.assign({
            output: conn,
            enabled: true,
            // Hyprland reads the running rate with more decimals than its mode list.
            mode: mode(w, h, hz + 0.002),
            x: x,
            y: 0,
            scale: 1,
            transform: 0,
            mirror: null,
            vrr: "fullscreen",
            ten_bit: false
        }, more ?? {});
        return {
            description: "Made-up " + model + " " + serial,
            make: "Made-up",
            model: model,
            serial: serial,
            modes: [mode(w, h, hz), mode(w, h, 120), mode(w, h, 60), mode(1920, 1080, 60), mode(1280, 720, 60)],
            now: now,
            key: "serial:" + serial,
            number: n,
            main: false,
            panel: conn.startsWith("eDP")
        };
    }
    function part(outputs, more) {
        return Object.assign({
            enable: true,
            outputs: outputs,
            trying: null,
            profile: null,
            profiles: [],
            new_set: false,
            loaded: true,
            include_line: "pcall(dofile, …)",
            main: outputs.find(o => o.main)?.now.output ?? null,
            main_from: "config",
            identify_seq: 0,
            export_lua: "",
            export_nix: "",
            error: null,
            snapped: null
        }, more ?? {});
    }
    function deskOutputs() {
        const one = out(2, "DP-1", "Ultrawide 34", "UW1", 3440, 1440, 144, 0);
        one.main = true;
        return [out(1, "DP-2", "QHD 27", "Q2", 2560, 1440, 180, -2560), one, out(3, "DP-3", "QHD 27", "Q3", 2560, 1440, 180, 3440)];
    }
    function desk(more) {
        return part(deskOutputs(), Object.assign({
            profile: "QHD 27 + Ultrawide 34 + QHD 27"
        }, more ?? {}));
    }
    function mirrored() {
        const o = deskOutputs();
        o[2].now.mirror = "DP-2";
        return part(o, {
            profile: null
        });
    }
    function laptop(more) {
        const p = out(1, "eDP-1", "", "BOE1", 1920, 1200, 60, 0, {
            scale: 1.25
        });
        p.main = true;
        return part([p, out(2, "HDMI-A-1", "Projector", "PJ1", 1920, 1080, 60, 1536)], more);
    }
}
