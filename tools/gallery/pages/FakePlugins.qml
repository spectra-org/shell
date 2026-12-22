pragma Singleton

import Quickshell
import QtQuick

// Fake state.plugins in the shape the plugin designs read: the VPN command
// module of the Plugins mockup (184 PG3) connected, connecting or off, its
// menu's configs, the Settings › Plugins list (running, stopped with
// its log, QML plugins loaded, failed and incompatible, a process plugin
// backing off) and the QML plugins the shell loads. Gallery only.
QtObject {
    readonly property var configs: [
        {
            label: "home",
            sub: "WireGuard · home.example",
            icon: "",
            checked: false
        },
        {
            label: "work",
            sub: "OpenVPN · vpn.work.example",
            icon: "",
            checked: false
        },
        {
            label: "nl-1",
            sub: "WireGuard · Mullvad NL",
            icon: "",
            checked: false
        },
        {
            label: "Disconnect",
            sub: "",
            icon: "link_off",
            checked: false
        }
    ]
    readonly property var privateTexts: ["home.example", "vpn.work.example", "Mullvad NL", "WireGuard · home.example"]

    // vpn: connected | connecting | off
    function vpn(st) {
        const on = st === "connected";
        return {
            text: on ? "home" : st === "connecting" ? "work" : "off",
            alt: "",
            icon: st === "off" ? "vpn_key_off" : "vpn_lock",
            tooltip: on ? "WireGuard · home.example" : st === "connecting" ? "Connecting to work…" : "No config up",
            state: on ? "on" : st === "connecting" ? "busy" : "off",
            class: [],
            percentage: null,
            private: true,
            actions: ["right_click", "scroll_up", "scroll_down"],
            menu: true,
            rows: configs.map((c, i) => Object.assign({}, c, {
                    checked: on && i === 0
                }))
        };
    }
    // has: its program's mode, or "look" for a look alone.
    function status(name, has, source, detail, health, more) {
        return Object.assign({
            name: name,
            program: has === "look" ? null : has,
            look: has === "look",
            source: source,
            detail: detail,
            slots: ["bar"],
            api: null,
            placed: true,
            health: health,
            reason: "",
            tries: 0,
            max_tries: 5,
            retry_s: null,
            since: new Date(2026, 11, 21, 13, 21).getTime() / 1000,
            log: "~/.local/state/spectra/plugins/" + name + ".log",
            tail: []
        }, more ?? {});
    }
    // The failed look first: Settings' first screen shows it open.
    readonly property var list: [status("vpn", "stream", "config.toml [[bar.custom]]", "vpn-ctl status --json --follow · stream", "running"), status("broken", "look", "~/.config/spectra/plugins/broken", "v0.1.0", "stopped", {
            api: "1",
            reason: "bar: Bar.qml:2:1: module \"NoSuchModule\" is not installed",
            tail: ["13:20:31 loading v0.1.0 (api 1)", "13:20:32 failed in bar: Bar.qml:2:1: module \"NoSuchModule\" is not installed"]
        }), status("ws-windows", "look", "~/.config/spectra/plugins/ws-windows", "v1.0.0", "running", {
            slots: ["bar", "popout", "widget"],
            api: "1"
        }), status("mail", "interval", "config.toml [[bar.custom]]", "notmuch count tag:unread · every 60 s", "stopped", {
            reason: "stopped (exit 127): sh: line 1: notmuch: command not found · gave up after 5 tries",
            tries: 5,
            tail: ["13:20:34 sh: line 1: notmuch: command not found", "13:20:34 stopped (exit 127): sh: line 1: notmuch: command not found", "13:20:34 restart in 60 s (5/5)", "13:21:34 sh: line 1: notmuch: command not found", "13:21:34 giving up"]
        }), status("radar", "look", "/nix/store/…-radar", "v2.0.0", "incompatible", {
            api: "2",
            reason: "needs api 2; this Spectra has 1.1"
        }), status("nm-watch", "running", "config.toml [plugins]", "/nix/store/…-nm-watch/bin/nm-watch", "backing_off", {
            api: "1.0",
            reason: "stopped (exit 1): nmcli: NetworkManager is not running",
            tries: 2,
            retry_s: 5
        })]

    // The QML plugins the shell loads (state.plugins.qml): the sample
    // (docs/examples/plugins/ws-windows) and a broken one (tools/gallery/plugins/broken).
    // A folder of this repo (the gallery's root is tools/gallery).
    function folder(rel) {
        return Quickshell.shellDir.replace(/\/+$/, "").replace(/\/tools\/gallery$/, "") + "/" + rel;
    }
    readonly property var qml: ({
            "ws-windows": {
                dir: folder("docs/examples/plugins/ws-windows"),
                version: "1.0.0",
                api: "1",
                slots: {
                    bar: folder("docs/examples/plugins/ws-windows/Bar.qml"),
                    popout: folder("docs/examples/plugins/ws-windows/Popout.qml"),
                    widget: folder("docs/examples/plugins/ws-windows/Widget.qml")
                },
                settings: {
                    max: 5
                },
                widget: null,
                rev: 0
            },
            "broken": {
                dir: folder("tools/gallery/plugins/broken"),
                version: "0.1.0",
                api: "1",
                slots: {
                    bar: folder("tools/gallery/plugins/broken/Bar.qml")
                },
                settings: {},
                widget: null,
                rev: 0
            }
        })

    // The part: the vpn module in state `st`; `failing` lists a stopped one.
    function info(st) {
        return {
            list: list,
            modules: st === "" ? {} : {
                vpn: vpn(st)
            },
            failing: true,
            qml: qml
        };
    }
}
