pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import "../../core"
import "../wallpaper"
import "apps"
import "calc"
import "modes.js" as Modes

// App launcher state (035) and its modes (095): apps (with an inline
// calculator row), commands ("<prefix>"), wallpapers ("<prefix>wall "),
// the calculator ("="). Data only, no visuals. The apps and their ranking:
// apps/; the calculator: calc/.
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
        calculator.ask(query, prefix);
    }

    LauncherCalc {
        id: calculator
        query: root.query
        prefix: root.prefix
        mode: root.mode
        rest: root.rest
    }
    readonly property var calcRow: calculator.row

    LauncherApps {
        id: appList
        hidden: root.info.hidden
        counts: root.info.counts
    }

    Connections {
        target: Daemon
        function onMessage(msg) {
            if (msg.type === "launcher") {
                root.info = Object.assign({}, root.defaults, msg);
                root.known = true;
            }
        }
        function onReset() {
            root.info = root.defaults;
            root.known = false;
        }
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

    // Commands other modules add (the phone's, 170), set by the design: rows
    // like the daemon's with an `extra` payload, carried out through
    // extraActivated() (a module never imports another).
    property var extra: []
    signal extraActivated(var cmd)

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
                const apps = appList.rank(query, extraRows(query));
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
        const entry = appList.entry(app?.id ?? "");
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
