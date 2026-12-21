import QtQuick
// The api plugins import (as `Spectra`): imported here so Quickshell
// scans it and serves it as a qs module.
import "api" as Api

// Loads one QML plugin slot (184) into `host` and reports the outcome to
// the daemon as health: a load or creation error marks it failed (the
// design draws a placeholder). Runtime errors inside a loaded plugin only
// reach the shell's log. Loads again when the daemon bumps its `rev`
// (Restart). Behaviour only; the design draws the slot.
//   name, slot ("bar" | "popout" | "widget"), host (the parent item),
//   monitor, popout ({open(), close()} or null)
//   item: the plugin's root (null while not loaded); error: why it failed
QtObject {
    id: root

    property string name: ""
    property string slot: "bar"
    property Item host: null
    property string monitor: ""
    property var popout: null

    readonly property var plugin: Plugins.qml(name)
    readonly property string file: plugin?.slots?.[slot] ?? ""
    readonly property int rev: plugin?.rev ?? 0
    readonly property string key: host !== null && file !== "" ? file + "#" + rev : ""

    property Item item: null
    property string error: ""
    readonly property bool failed: error !== ""

    property PluginContext ctx: PluginContext {
        name: root.name
        slot: root.slot
        monitor: root.monitor
        settings: root.plugin?.settings ?? ({})
        popout: root.popout
    }
    property Component component: null

    onKeyChanged: Qt.callLater(load)
    Component.onCompleted: load()
    Component.onDestruction: unload()

    function unload(): void {
        ctx.stopAll();
        if (item !== null)
            item.destroy();
        item = null;
        component = null;
    }
    // The error without the folder's path: "Bar.qml:3:1: Syntax error".
    function clean(text: string): string {
        const dir = "file://" + (plugin?.dir ?? "") + "/";
        return text.split(dir).join("").replace(/\?rev=\d+/g, "").trim();
    }
    function fail(text: string): void {
        error = clean(text) || "failed to load";
        console.info("plugin " + name + " (" + slot + "): " + error);
        Plugins.report(name, slot, rev, error);
    }
    function load(): void {
        unload();
        error = "";
        if (key === "")
            return;
        // A restart's rev in the URL: the engine compiles the file anew.
        const c = Qt.createComponent("file://" + file + "?rev=" + rev, Component.PreferSynchronous);
        component = c;
        if (c.status === Component.Loading)
            c.statusChanged.connect(() => {
                if (root.component === c)
                    root.create(c);
            });
        else
            create(c);
    }
    function create(c: Component): void {
        if (c.status !== Component.Ready) {
            if (c.status === Component.Error)
                fail(c.errorString());
            return;
        }
        const it = c.createObject(host, {
            plugin: ctx
        });
        if (it === null) {
            fail("could not create its root" + (c.errorString() ? ": " + c.errorString() : ""));
            return;
        }
        item = it;
        Plugins.report(name, slot, rev, "");
    }
}
