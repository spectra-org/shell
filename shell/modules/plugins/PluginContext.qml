import QtQuick

// One loaded plugin instance's own part of the api (184): handed to the
// plugin's root as `plugin`. Data and calls only.
//   name, slot, monitor (this instance's screen), settings ([plugins.<name>.settings])
//   run(cmd, done): cmd an argv array, or a string for `sh -c`; done(code, lines, error)
//   stream(cmd, onLine, onExit): returns {stop()}; onExit(code, error)
//   log(text): a line in the plugin's log
//   openPopout(), closePopout(): its popout (bar instances with a popout slot)
QtObject {
    id: root

    property string name: ""
    property string slot: ""
    property string monitor: ""
    property var settings: ({})
    // {open(), close()} from the design; null: no popout here
    property var popout: null
    // The streams this instance opened (stopped when it unloads).
    property var streams: []

    function argv(cmd: var): var {
        if (Array.isArray(cmd))
            return cmd.map(a => String(a));
        return ["sh", "-c", String(cmd)];
    }
    function run(cmd: var, done: var): void {
        Plugins.call(name, "run", argv(cmd), null, done ?? null);
    }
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
    function stopAll(): void {
        for (const id of streams)
            Plugins.stop(name, id);
        streams = [];
    }
    function log(text: var): void {
        Plugins.logLine(name, String(text));
    }
    function openPopout(): void {
        if (popout)
            popout.open();
    }
    function closePopout(): void {
        if (popout)
            popout.close();
    }
}
