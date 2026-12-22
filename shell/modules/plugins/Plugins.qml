pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// Plugins' data (184): state.plugins from the daemon. Data only.
//   info: {list, modules, failing, qml}; list: every plugin with its health
//   module(name): a program's value while the bar shows it (null:
//       hidden: not running, failed, or no value yet)
//   sharing: a share is on (private modules hide their text)
//   label(m): the entry's short label (alt first), "" while private and sharing
//   act(op, name, row): click, right_click, middle_click, scroll_up,
//       scroll_down, menu, pick (row), restart, log
//   ownBar(name): its look draws its bar entry (else its program's value
//       is drawn in the standard style)
//   send(name, data): a look's message to its program
// Looks:
//   qml(name): what the shell loads ({dir, slots, settings, widget, rev}) or null
//   widgets: the names of QML plugins with a placed desktop widget
//   report(name, slot, rev, error): a slot loaded ("") or failed, once per rev
//   call(name, op, argv, onLine, onDone): run | stream through the daemon;
//       returns the call's id. onLine(line) per stream line; onDone(code,
//       lines, error) at the end. stop(name, id) ends a stream.
//   logLine(name, text): a line in the plugin's log
Singleton {
    id: root

    readonly property var info: Daemon.state?.plugins ?? ({
            list: [],
            modules: ({}),
            failing: false,
            qml: ({})
        })
    readonly property bool failing: info.failing === true
    readonly property bool sharing: Daemon.state?.share_hold === true || (Daemon.state?.modes ?? []).includes("sharing")
    readonly property var widgets: {
        const q = info.qml ?? {};
        return Object.keys(q).filter(n => q[n].widget && q[n].slots?.widget);
    }

    // "<name>/<slot>" -> "<rev>:<error>" last reported
    property var reported: ({})
    property int nextId: 1
    // id -> {name, onLine, onDone}
    property var calls: ({})

    function module(name: string): var {
        return info.modules?.[name] ?? null;
    }
    function hides(m: var): bool {
        return (m?.private ?? false) && sharing;
    }
    function label(m: var): string {
        if (!m || hides(m))
            return "";
        return m.alt !== "" ? m.alt : m.text;
    }
    function act(op: string, name: string, row: var): void {
        const msg = {
            type: "plugin",
            op: op,
            name: name
        };
        if (row !== undefined && row !== null)
            msg.row = row;
        Daemon.send(msg);
    }

    function ownBar(name: string): bool {
        const p = (info.list ?? []).find(p => p.name === name);
        return (p?.look ?? false) && (p?.slots ?? []).includes("bar");
    }
    function send(name: string, data: var): void {
        Daemon.send({
            type: "plugin",
            op: "send",
            name: name,
            text: JSON.stringify(data === undefined ? null : data)
        });
    }
    function qml(name: string): var {
        return info.qml?.[name] ?? null;
    }
    function report(name: string, slot: string, rev: int, error: string): void {
        const key = name + "/" + slot;
        const val = rev + ":" + error;
        if (reported[key] === val)
            return;
        reported[key] = val;
        const msg = {
            type: "plugin",
            op: error === "" ? "loaded" : "failed",
            name: name,
            slot: slot
        };
        if (error !== "")
            msg.text = error;
        Daemon.send(msg);
    }
    // Gallery: function(argv, done) that answers `run` calls here; the
    // gallery has no daemon to run them.
    property var localRun: null

    function call(name: string, op: string, argv: var, onLine: var, onDone: var): int {
        const id = nextId++;
        if (op === "run" && localRun) {
            localRun(argv, onDone);
            return id;
        }
        calls[id] = {
            name: name,
            onLine: onLine,
            onDone: onDone
        };
        Daemon.send({
            type: "plugin",
            op: op,
            name: name,
            id: id,
            argv: argv
        });
        return id;
    }
    function stop(name: string, id: int): void {
        if (!(id in calls))
            return;
        delete calls[id];
        Daemon.send({
            type: "plugin",
            op: "stop",
            name: name,
            id: id
        });
    }
    function logLine(name: string, text: string): void {
        Daemon.send({
            type: "plugin",
            op: "log_line",
            name: name,
            text: text
        });
    }

    Connections {
        target: Daemon
        function onMessage(msg) {
            if (msg.type !== "plugin_out")
                return;
            const c = root.calls[msg.id];
            if (!c || c.name !== msg.name)
                return;
            if (!msg.done) {
                for (const l of msg.lines)
                    if (c.onLine)
                        c.onLine(l);
                return;
            }
            delete root.calls[msg.id];
            if (c.onDone)
                c.onDone(msg.code ?? null, msg.lines, msg.error ?? "");
        }
        // A new daemon has none of the old calls or reports.
        function onReset() {
            root.calls = {};
            root.reported = {};
        }
    }
}
