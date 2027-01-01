pragma Singleton

import Quickshell
import QtQuick
import "../shell/core"
import "../shell/contracts" as Contracts

// workspaces@1 for the gallery: the contract's fakes and states built from
// them, pinned (Router.pinned) while a page shows them (PinWorkspaces).
Singleton {
    id: root

    readonly property Contracts.Workspaces fakes: Contracts.Workspaces {}
    // DP-1 on 2; windows on 1, 2 and 4 (contracts/workspaces/fakes/desk.json).
    readonly property var desk: fakes.scenarios.desk.state

    // The desk's workspaces on each of `monitors` ([{name, special}]), the
    // k-th one's ids moved on by 10 k: each bar shows 1-5 (per_monitor 10).
    function on(monitors: var): var {
        const ws = [];
        const ms = monitors.map((m, k) => {
            for (const w of root.desk.workspaces)
                ws.push(Object.assign({}, w, {
                    id: w.id + 10 * k,
                    name: String(w.id + 10 * k),
                    monitor: m.name
                }));
            return {
                name: m.name,
                active: 2 + 10 * k,
                special: m.special ?? "",
                focused: k === 0
            };
        });
        return {
            monitors: ms,
            workspaces: ws
        };
    }

    property int pins: 0
    function pin(state: var): void {
        pins++;
        Router.pinned = Object.assign({}, Router.pinned, {
            "workspaces@1": state
        });
    }
    function unpin(): void {
        pins = Math.max(0, pins - 1);
        if (pins > 0)
            return;
        const next = Object.assign({}, Router.pinned);
        delete next["workspaces@1"];
        Router.pinned = next;
    }
}
