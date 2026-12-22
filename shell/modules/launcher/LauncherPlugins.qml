pragma Singleton

import Quickshell
import QtQuick
import "modes.js" as Modes

// Plugins' commands in the launcher (185 PX3): rows in the commands mode
// beside Spectra's own, a chip naming the plugin; a "…" command's pick
// list (the program's menu rows: a chip-like icon in the field, typing
// filters, Esc goes back). The design hands the plugins' data in and
// carries the choices out (a module never imports another).
//   commands: the plugins' commands (PluginPlaces.commands, set by the design)
//   pick: the command whose list shows ({plugin, id, name, icon}) or null
//   pickRows: its rows ({label, sub, icon, checked}, set by the design)
//   run(cmd), picked(pick, row): what the design carries out
Singleton {
    id: root

    property var commands: []
    property var pick: null
    property var pickRows: []
    // The search to go back to on Esc.
    property string before: ""
    signal run(var cmd)
    signal picked(var pick, int row)

    // With an empty search at most 3 per plugin; every match on a search.
    function ranked(q: string): var {
        const all = Modes.rankCommands(commands, q);
        if (q.trim() !== "")
            return all;
        const seen = {};
        return all.filter(c => (seen[c.plugin] = (seen[c.plugin] ?? 0) + 1) <= 3);
    }
    function rows(q: string): var {
        return ranked(q).map(c => ({
                    kind: "command",
                    id: "plugin:" + c.plugin + ":" + c.id,
                    cmd: c,
                    name: c.action === "rows" ? c.name.replace(/(…|\.\.\.)?$/, "…") : c.name,
                    description: c.description,
                    icon: c.icon || "extension"
                }));
    }
    function pickResults(q: string): var {
        const needle = q.trim().toLowerCase();
        return pickRows.map((r, i) => ({
                    kind: "pick",
                    id: "pick:" + i,
                    row: i,
                    name: r.label,
                    description: r.sub,
                    icon: r.icon || pick?.icon || "extension",
                    checked: r.checked
                })).filter(r => needle === "" || (r.name + " " + r.description).toLowerCase().includes(needle));
    }
    // Enter on a plugin command: a pick list stays in the launcher; the
    // rest closes it (the caller) and goes to the design.
    function activate(cmd: var, query: string): bool {
        root.run(cmd);
        if (cmd.action !== "rows")
            return false;
        enter(cmd.plugin, cmd.id, query);
        return true;
    }
    function enter(plugin: string, id: string, query: string): void {
        const c = commands.find(c => c.plugin === plugin && c.id === id);
        before = query;
        pick = {
            plugin: plugin,
            id: id,
            name: c?.name ?? id,
            icon: c?.icon || "extension"
        };
    }
    function choose(row: int): void {
        const p = pick;
        pick = null;
        root.picked(p, row);
    }
    // Esc: the search it came from (and true), or nothing to go back to.
    function back(): string {
        pick = null;
        return before;
    }
}
