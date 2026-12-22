pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"

// Plugins' launcher commands and windows (185): data and calls only; the
// design draws the windows and links the launcher.
//   commands: every running plugin's ({plugin, id, name, description, icon,
//       keywords, action: send|exec|window|popout|rows, state})
//   run(c): carries out a command: a window or popout opens here, the rest
//       goes to the daemon (a `rows` one also asks for its pick list)
//   runId(name, id): the same by name (a keybind)
//   windowOpen(name), openWindow(name), closeWindow(name): its window
//       (a `window` slot); its program hears each change
//   popoutAsk: {name, screen, seq}: open this plugin's popout there
//   rowsAsk: {name, id, seq}: show this command's pick list
//   the daemon's asks (`spectra plugin run`): carried out the same way
Singleton {
    id: root

    readonly property var commands: Plugins.info.commands ?? []
    // name -> true while its window shows
    property var windows: ({})
    property var popoutAsk: null
    property var rowsAsk: null
    property int seq: 0
    // The daemon's last ask seen (-1: none yet since it connected).
    property int lastAsk: -1

    function windowOpen(name: string): bool {
        return windows[name] === true;
    }
    function hasWindow(name: string): bool {
        return (Plugins.qml(name)?.window ?? null) !== null;
    }
    function setWindow(name: string, open: bool): void {
        if (windowOpen(name) === open)
            return;
        const w = Object.assign({}, windows);
        w[name] = open;
        windows = w;
        Daemon.send({
            type: "plugin",
            op: "window",
            name: name,
            text: open ? "open" : "closed"
        });
    }
    function openWindow(name: string): void {
        if (hasWindow(name))
            setWindow(name, true);
        else
            console.info("plugin " + name + ": no window");
    }
    function closeWindow(name: string): void {
        setWindow(name, false);
    }
    function focused(): string {
        return Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
    }
    function carry(name: string, id: string, action: string): void {
        if (action === "window")
            openWindow(name);
        else if (action === "popout")
            popoutAsk = {
                name: name,
                screen: focused(),
                seq: ++seq
            };
        else if (action === "rows")
            rowsAsk = {
                name: name,
                id: id,
                seq: ++seq
            };
    }
    function run(c: var): void {
        if (c.action === "window" || c.action === "popout")
            return carry(c.plugin, c.id, c.action);
        Daemon.send({
            type: "plugin",
            op: "command",
            name: c.plugin,
            text: c.id
        });
    }
    function runId(name: string, id: string): void {
        const c = commands.find(c => c.plugin === name && c.id === id);
        if (c)
            run(c);
        else
            Plugins.logLine(name, "keybind " + id + ": no such command now");
    }

    // A keybind per command, `spectra:plugin:<name>:<id>`, and per window,
    // `spectra:plugin:<name>:window`: registered while the plugin runs (an
    // announced command's once it is announced).
    // "<name>:<id>" strings: kept bindings stay registered across changes.
    readonly property var binds: {
        const q = Plugins.info.qml ?? {};
        const w = Object.keys(q).filter(n => q[n].window).map(n => n + ":window");
        return commands.filter(c => c.id !== "window").map(c => c.plugin + ":" + c.id).concat(w);
    }
    Variants {
        model: root.binds
        delegate: GlobalShortcut {
            required property string modelData
            readonly property string plugin: modelData.slice(0, modelData.lastIndexOf(":"))
            readonly property string cmd: modelData.slice(modelData.lastIndexOf(":") + 1)
            appid: "spectra"
            name: "plugin:" + modelData
            description: "Plugin " + plugin + ": " + cmd
            onPressed: cmd === "window" ? root.openWindow(plugin) : root.runId(plugin, cmd)
        }
    }

    readonly property var ask: Plugins.info.ask ?? null
    onAskChanged: {
        const s = ask?.seq ?? 0;
        // The first one after a (re)connect is old news.
        if (lastAsk >= 0 && s > lastAsk)
            carry(ask.plugin, ask.command, ask.action);
        lastAsk = s;
    }
    Connections {
        target: Daemon
        function onReset() {
            root.lastAsk = -1;
            root.windows = {};
        }
    }
}
