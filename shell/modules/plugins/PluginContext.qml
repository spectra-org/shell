import QtQuick

// One loaded plugin instance's own part of the api (184): handed to the
// plugin's root as `plugin`. Data and calls only. The comment above each
// member is its reference (tools/plugin-api, the docs site); "Internal:"
// marks the shell's own.
QtObject {
    id: root

    // The plugin's name (`[plugins.<name>]`).
    property string name: ""
    // This instance's slot: `"bar"`, `"popout"`, `"widget"`, `"window"`
    // or `"settings"`.
    property string slot: ""
    // The connector of the screen this instance is on (`"DP-1"`).
    property string monitor: ""
    // The `[plugins.<name>.settings]` table.
    property var settings: ({})
    // Its program's latest value (`{text, icon, tooltip, state, ...}`),
    // null while it has none (no program, not running yet, failed).
    readonly property var value: Plugins.module(name)
    // The `data` of its program's latest value: anything the program sends
    // for the look (null without one). `onDataChanged` follows each change.
    readonly property var data: value?.data ?? null
    // Its program runs and has sent a value.
    readonly property bool running: value !== null
    // Internal: {open(), close()} from the design; null: no popout here.
    property var popout: null
    // Internal: the streams this instance opened (stopped when it unloads).
    property var streams: []

    // Internal: a command as an argv array.
    function argv(cmd: var): var {
        if (Array.isArray(cmd))
            return cmd.map(a => String(a));
        return ["sh", "-c", String(cmd)];
    }
    // Runs a command in the daemon and calls `done(code, lines, error)` once
    // it exits (30 s at most, 1000 lines). `cmd`: an argv array, or a
    // string for `sh -c`.
    function run(cmd: var, done: var): void {
        Plugins.call(name, "run", argv(cmd), null, done ?? null);
    }
    // Calls `onLine(line)` for each line of a command's output until it
    // exits, then `onExit(code, error)`; returns `{stop()}`. Stopped when the
    // slot goes away.
    function stream(cmd: var, onLine: var, onExit: var): var {
        const id = Plugins.call(name, "stream", argv(cmd), onLine ?? null, (code, lines, error) => {
            root.streams = root.streams.filter(s => s !== id);
            if (onExit)
                onExit(code, error);
        });
        streams = streams.concat([id]);
        return {
            stop: () => {
                root.streams = root.streams.filter(s => s !== id);
                Plugins.stop(root.name, id);
            }
        };
    }
    // Internal: stops every stream of this instance.
    function stopAll(): void {
        for (const id of streams)
            Plugins.stop(name, id);
        streams = [];
    }
    // Sends `data` (any JSON value) to its program: a running one gets
    // `{"type": "message", "data": …}`, an interval one runs at once with it
    // in `SPECTRA_MESSAGE`.
    function send(data: var): void {
        Plugins.send(name, data);
    }
    // A line in the plugin's log (`~/.local/state/spectra/plugins/<name>.log`).
    function log(text: var): void {
        Plugins.logLine(name, String(text));
    }
    // Opens the plugin's popout beside its bar entry (a bar instance with
    // a popout slot).
    function openPopout(): void {
        if (popout)
            popout.open();
    }
    // Closes it again.
    function closePopout(): void {
        if (popout)
            popout.close();
    }
    // Its window shows (a `window` look part; api 1.2).
    readonly property bool windowOpen: PluginPlaces.windowOpen(name)
    // Opens the plugin's window (`[look] window`), or raises it.
    function openWindow(): void {
        PluginPlaces.openWindow(name);
    }
    // Closes it.
    function closeWindow(): void {
        PluginPlaces.closeWindow(name);
    }
}
