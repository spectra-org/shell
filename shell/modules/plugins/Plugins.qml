pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// Plugins' data (184): state.plugins from the daemon. Data only.
//   info: {list, modules, failing}; list: every plugin with its health
//   module(name): a command module's value while the bar shows it (null:
//       hidden: not running, failed, or no value yet)
//   sharing: a share is on (private modules hide their text)
//   label(m): the entry's short label (alt first), "" while private and sharing
//   act(op, name, row): click, right_click, middle_click, scroll_up,
//       scroll_down, menu, pick (row), restart, log
Singleton {
    id: root

    readonly property var info: Daemon.state?.plugins ?? ({
            list: [],
            modules: ({}),
            failing: false
        })
    readonly property bool failing: info.failing === true
    readonly property bool sharing: Daemon.state?.share_hold === true || (Daemon.state?.modes ?? []).includes("sharing")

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
}
