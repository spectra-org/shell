pragma Singleton

import QtQuick

// Fake state.plugins in the shape the plugin designs read: the VPN command
// module of the Plugins mockup (184 PG3) connected, connecting or off, its
// menu's configs, and the Settings › Plugins list (running, stopped with
// its log, a QML plugin this build doesn't load yet, a process plugin
// backing off). Gallery only.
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
    function status(name, kind, source, detail, health, more) {
        return Object.assign({
            name: name,
            kind: kind,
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
    readonly property var list: [status("vpn", "command", "config.toml [[bar.custom]]", "vpn-ctl status --json --follow · stream", "running"), status("mail", "command", "config.toml [[bar.custom]]", "notmuch count tag:unread · every 60 s", "stopped", {
            reason: "stopped (exit 127): sh: line 1: notmuch: command not found · gave up after 5 tries",
            tries: 5,
            tail: ["13:20:34 sh: line 1: notmuch: command not found", "13:20:34 stopped (exit 127): sh: line 1: notmuch: command not found", "13:20:34 restart in 60 s (5/5)", "13:21:34 sh: line 1: notmuch: command not found", "13:21:34 giving up"]
        }), status("ws-windows", "qml", "/nix/store/…-ws-windows", "", "off", {
            reason: "QML plugins are not loaded by this build yet"
        }), status("nm-watch", "process", "config.toml [plugins]", "/nix/store/…-nm-watch/bin/nm-watch", "backing_off", {
            api: "1.0",
            reason: "stopped (exit 1): nmcli: NetworkManager is not running",
            tries: 2,
            retry_s: 5
        })]

    // The part: the vpn module in state `st`; `failing` lists a stopped one.
    function info(st) {
        return {
            list: list,
            modules: st === "" ? {} : {
                vpn: vpn(st)
            },
            failing: true
        };
    }
}
