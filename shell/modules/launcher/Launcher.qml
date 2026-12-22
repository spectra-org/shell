pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import "../../core"
import "../wallpaper"
import "fzf.js" as Fzf
import "modes.js" as Modes

// App launcher state and ranking (035), and its modes (095): apps (with an
// inline calculator row), commands ("<prefix>"), wallpapers
// ("<prefix>wall "), the calculator ("="). Data only, no visuals.
Singleton {
    id: root

    property bool open: false
    // Monitor name the launcher opened on (the focused one at that time).
    property string screenName: ""
    property string query: ""

    // The last `launcher` reply (counts, hidden ids, terminal, look,
    // position, favourites, commands); `known`: one came since the daemon
    // last (re)connected.
    readonly property var defaults: ({
            counts: {},
            hidden: [],
            terminal: ["kitty"],
            look: "tint",
            position: "bottom",
            favourites: [],
            prefix: ">",
            commands: [],
            countdown_s: 5
        })
    property var info: defaults
    property bool known: false

    readonly property string prefix: root.info.prefix || ">"
    readonly property var parsed: Modes.parse(query, prefix)
    // "apps" | "commands" | "wallpapers" | "calc"
    readonly property string mode: parsed.mode
    readonly property string rest: parsed.rest

    onModeChanged: {
        LauncherCommands.cancel();
        if (mode === "wallpapers")
            LauncherWallpapers.enter(screenName);
        else
            LauncherWallpapers.leave();
    }
    onQueryChanged: {
        LauncherCommands.cancel();
        askCalc();
    }

    // The calculator (095): the daemon evaluates the search; a reply counts
    // only for the search it was asked for.
    property var calc: ({
            expr: "",
            value: null,
            error: null
        })
    readonly property string calcExpr: mode === "calc" ? rest : (mode === "apps" ? query : "")

    // Called from onQueryChanged: parses the query itself. The bindings that
    // hang off `query` (parsed, mode, calcExpr) may not have caught up yet
    // in that handler, and reading them asked for the previous search: the
    // result came one keystroke late and never matched (the live bug).
    function askCalc(): void {
        const p = Modes.parse(query, prefix);
        const expr = (p.mode === "calc" ? p.rest : (p.mode === "apps" ? query : "")).trim();
        if (expr === "" && p.mode !== "calc") {
            calc = {
                expr: "",
                value: null,
                error: null
            };
            return;
        }
        Daemon.send({
            type: "calc",
            expr: expr,
            force: p.mode === "calc"
        });
    }

    Connections {
        target: Daemon
        function onMessage(msg) {
            if (msg.type === "launcher") {
                root.info = Object.assign({}, root.defaults, msg);
                root.known = true;
            } else if (msg.type === "calc" && msg.expr === root.calcExpr.trim())
                root.calc = {
                    expr: msg.expr,
                    value: msg.value ?? null,
                    error: msg.error ?? null
                };
        }
        function onReset() {
            root.info = root.defaults;
            root.known = false;
        }
    }

    readonly property var calcRow: {
        if (calc.expr !== calcExpr.trim())
            return null;
        if (calc.value !== null)
            return {
                kind: "calc",
                id: "calc:" + calc.value,
                name: "= " + calc.value,
                description: calc.expr,
                value: calc.value
            };
        if (mode === "calc")
            return {
                kind: "calc",
                id: "calc:error",
                name: calc.error ?? "Type an expression",
                description: calc.expr,
                value: null
            };
        return null;
    }

    // Look, placement and favourites from the daemon (051), checked.
    readonly property string look: root.info.look === "filled" ? "filled" : "tint"
    readonly property string position: ["bottom", "top", "center", "bar", "corner"].includes(root.info.position) ? root.info.position : "bottom"
    readonly property var favourites: new Set(root.info.favourites ?? [])

    // Open and ready to draw (051): the place comes with the `launcher`
    // reply, which show() asks for. Until the first reply since the daemon
    // (re)connected, the launcher waits for it (at most `waitMs`, then it
    // shows with the defaults), so it never flashes in the wrong place.
    readonly property bool shown: open && (root.known || waited)
    property bool waited: false
    readonly property int waitMs: 300

    Timer {
        id: wait
        interval: root.waitMs
        onTriggered: root.waited = true
    }

    // Installed, non-hidden apps. Counts for uninstalled apps are never seen.
    readonly property var appsLive: {
        const hidden = new Set(root.info.hidden);
        return DesktopEntries.applications.values.filter(e => !hidden.has(e.id));
    }
    // appsLive once it has settled: Quickshell rescans the desktop entries
    // now and then and rebuilds the list one entry at a time, which would
    // otherwise rebuild the results (and reset the launcher) many times.
    // The apps are plain copies (id, name, comment, genericName, icon): a
    // rescan deletes the desktop entry objects and makes new ones, and rows
    // holding the old ones would read null. launch() finds the live entry by
    // id. A rescan that changes nothing leaves `apps` as it is.
    property var apps: []
    property string appsKey: ""
    onAppsLiveChanged: settle.restart()

    Timer {
        id: settle
        interval: 200
        onTriggered: {
            const copies = root.appsLive.filter(e => e).map(e => ({
                        id: e.id,
                        name: e.name ?? "",
                        comment: e.comment ?? "",
                        genericName: e.genericName ?? "",
                        keywords: e.keywords ?? [],
                        icon: e.icon ?? ""
                    }));
            const key = JSON.stringify(copies);
            if (key !== root.appsKey) {
                root.appsKey = key;
                root.apps = copies;
            }
        }
    }

    function entry(id) {
        return DesktopEntries.applications.values.find(e => e && e.id === id) ?? null;
    }

    // Rebuilt only when the app list changes, not on every keystroke.
    readonly property var finder: new Fzf.Finder(apps, {
        selector: e => e.name ?? ""
    })

    // Commands other modules add (the phone's, 170), set by the design: rows
    // like the daemon's with an `extra` payload, carried out through
    // extraActivated() (a module never imports another).
    property var extra: []
    signal extraActivated(var cmd)

    // `more`: rows placed after the apps whose name matched (the extra ones).
    function rank(q, more) {
        const counts = root.info.counts;
        const count = e => counts[e.id] ?? 0;
        const name = e => e.name ?? "";
        if (q.trim() === "") {
            return apps.slice().sort((a, b) => count(b) - count(a) || name(a).localeCompare(name(b)));
        }
        // Plain matches before fuzzy ones: the name starts with the query,
        // then a word in it does, then it contains the query; letters merely
        // in order ("fir" in "Age of EmpIRes") come last.
        const needle = q.trim().toLowerCase();
        const tier = e => {
            const n = name(e).toLowerCase();
            if (n.startsWith(needle))
                return 0;
            if (n.split(/[^\p{L}\p{N}]+/u).some(w => w.startsWith(needle)))
                return 1;
            return n.includes(needle) ? 2 : 3;
        };
        const named = finder.find(q.trim()).map(r => ({
                    item: r.item,
                    score: r.score,
                    tier: tier(r.item)
                })).sort((a, b) => a.tier - b.tier || b.score - a.score || count(b.item) - count(a.item) || name(a.item).length - name(b.item).length || name(a.item).localeCompare(name(b.item))).map(r => r.item);
        // Apps whose name did not match come after every name match, ranked by
        // their keywords, generic name and comment (141).
        const hit = new Set(named.map(e => e.id));
        return named.concat(more ?? [], Modes.rankByText(apps.filter(e => !hit.has(e.id)), q, count));
    }

    // Command rows as list rows (ids prefixed so they never meet an app's);
    // the extra ones after Spectra's own, then the plugins' (185).
    function commandRows(q) {
        const ranked = Modes.rankCommands(LauncherCommands.commands.concat(root.extra, LauncherPlugins.shown(q)), q);
        return ranked.map(c => c.plugin !== undefined ? LauncherPlugins.row(c) : toRows([c])[0]);
    }

    // The apps search's hint (185 PX3): "3 commands match · type >con or Tab".
    readonly property int commandMatches: mode === "apps" && query.trim() !== "" && !LauncherPlugins.pick ? Modes.rankCommands(LauncherCommands.commands.concat(root.extra, LauncherPlugins.commands), query).length : 0
    readonly property string hint: commandMatches === 0 ? "" : commandMatches + (commandMatches === 1 ? " command matches" : " commands match") + " · type " + prefix + query.trim() + " or Tab"
    // Tab with a hint: the search moves into the commands mode.
    function intoCommands(): void {
        query = prefix + query;
    }

    // The extra rows for a search in the apps mode (none for an empty one).
    function extraRows(q) {
        return q.trim() === "" ? [] : toRows(Modes.rankCommands(root.extra, q));
    }

    function toRows(commands) {
        return commands.map(c => ({
                    kind: "command",
                    id: "cmd:" + c.id,
                    cmd: c,
                    name: c.name,
                    description: c.description,
                    icon: c.icon
                }));
    }

    // The rows for the current mode. Apps carry no `kind`.
    readonly property var results: {
        if (LauncherPlugins.pick)
            return LauncherPlugins.pickResults(query);
        switch (mode) {
        case "commands":
            return commandRows(rest);
        case "wallpapers":
            // The pictures for the strip (WallpaperStrip), ranked as the picker does.
            return Wallpaper.rank(rest);
        case "calc":
            return calcRow ? [calcRow] : [];
        default:
            {
                const apps = rank(query, extraRows(query));
                return calcRow ? [calcRow, ...apps] : apps;
            }
        }
    }

    // Enter (or a click) on a row.
    function activate(row) {
        switch (row?.kind) {
        case "command":
            if (row.cmd.plugin === undefined)
                LauncherCommands.activate(row.cmd);
            else if (LauncherPlugins.activate(row.cmd, query))
                query = "";
            else
                hide();
            break;
        case "pick":
            LauncherPlugins.choose(row.row);
            hide();
            break;
        case "calc":
            if (row.value !== null) {
                Quickshell.clipboardText = row.value;
                hide();
            }
            break;
        case undefined:
            if (row)
                launch(row);
            break;
        }
    }

    function enterWallpapers() {
        query = Modes.wallpapers(prefix);
    }

    function show() {
        screenName = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
        waited = false;
        wait.restart();
        open = true;
        Daemon.send({
            type: "launcher"
        });
    }

    function hide() {
        wait.stop();
        LauncherCommands.cancel();
        LauncherWallpapers.leave();
        LauncherPlugins.pick = null;
        open = false;
        query = "";
    }

    function toggle() {
        if (open)
            hide();
        else
            show();
    }

    // `app`: an app copy (or anything with the desktop id as `id`).
    function launch(app) {
        const entry = root.entry(app?.id ?? "");
        if (!entry) {
            console.warn("launcher: app gone: " + (app?.id ?? ""));
            hide();
            return;
        }
        Daemon.send({
            type: "launched",
            app: entry.id
        });
        // Same as entry.execute(), but apps start in $HOME, not in qs's cwd,
        // and in their own systemd scope (a restart of spectra.service
        // leaves them running).
        const command = entry.runInTerminal ? [...Array.from(root.info.terminal), ...Array.from(entry.command)] : Array.from(entry.command);
        Quickshell.execDetached({
            command: AppScope.command(entry.id, command),
            workingDirectory: entry.workingDirectory || Quickshell.env("HOME"),
            // The session's own Qt settings, not the shell's (045).
            environment: SessionEnv.restore
        });
        hide();
    }

    GlobalShortcut {
        appid: "spectra"
        name: "launcher"
        description: "Toggle the app launcher"
        onPressed: root.toggle()
    }

    // `qs ipc call launcher toggle|search <text>`: compositors without Hyprland's global
    // shortcuts, and scripted runs (tools/demo).
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            root.toggle();
        }
        // Opens it on a search (">con": the commands mode).
        function search(text: string): void {
            if (!root.open)
                root.show();
            root.query = text;
        }
    }

    // A SUPER tap event from elsewhere (Caelestia's interrupt, 053).
    function tap(event: string): void {
        superTap.send(event);
    }

    SuperTap {
        id: superTap
        onToggle: root.toggle()
    }
}
