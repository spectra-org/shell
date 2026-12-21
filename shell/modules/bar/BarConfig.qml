pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// Bar config per screen, from `state.bar`. Data only, no visuals.
Singleton {
    id: root

    // Used while the daemon is down or `state` is still null.
    // Must match spectra_core::model::Bar::default().
    readonly property var builtinDefault: ({
            enable: true,
            position: "left",
            corners: "all",
            entries: ["workspaces", "spacer", "tray", "clock", "audio", "modes"],
            workspaces: {
                shown: 5,
                per_monitor: 10,
                other_monitors: false,
                look: "dots",
                special: {
                    place: "pill",
                    show: "all",
                    when: "open",
                    name: false,
                    windows: false,
                    icons: {}
                }
            },
            tray: {
                groups: [],
                rest_collapsed: false,
                look: "pills",
                submenu: "title",
                menu_icons: "glyphs",
                recolour: true,
                tint: "spread",
                tint_strength: 0.6,
                move_menu: false
            },
            clock: {
                format: "hh\nmm"
            },
            audio: {
                step: 0.05,
                max: 1.0,
                look: "ring",
                icons: {},
                skip: [],
                skip_inputs: [],
                click: "next-output",
                middle_click: "mute",
                right_click: "popout",
                scroll: "volume",
                popout: {
                    enable: true,
                    open: "hover",
                    sections: ["outputs", "volume", "inputs", "mic"]
                }
            },
            privacy: {
                show: "used"
            },
            nextcloud: {
                show: "active"
            }
        })

    // {default: Bar, monitors: {name: Bar}}. Every `state` message is a fresh
    // JSON.parse, so a bar object is replaced only when its content changes;
    // otherwise each bar's Repeaters would rebuild on every state push.
    property var current: ({
            default: builtinDefault,
            monitors: {}
        })
    property string lastJson: ""

    function resolve() {
        const bar = Daemon.state?.bar ?? null;
        const json = JSON.stringify(bar);
        if (json === lastJson)
            return;
        lastJson = json;
        const keep = (old, next) => old !== undefined && JSON.stringify(old) === JSON.stringify(next) ? old : next;
        const def = keep(current.default, bar?.default ?? builtinDefault);
        const monitors = {};
        for (const name in bar?.monitors ?? {})
            monitors[name] = keep(current.monitors[name], bar.monitors[name]);
        current = {
            default: def,
            monitors: monitors
        };
    }

    Component.onCompleted: resolve()

    Connections {
        target: Daemon

        function onStateChanged() {
            root.resolve();
        }
    }

    // Same object as long as this screen's bar content is unchanged.
    function forScreen(name) {
        return current.monitors[name] ?? current.default;
    }

    // Every bar the shell may show right now.
    readonly property var knownBars: {
        const bars = [builtinDefault, current.default];
        for (const name in current.monitors)
            bars.push(current.monitors[name]);
        return bars;
    }

    readonly property bool needsSeconds: knownBars.some(b => (b.clock?.format ?? "").includes("s"))
}
