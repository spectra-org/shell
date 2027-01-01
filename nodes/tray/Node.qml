import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import QtQuick
import Spectra.Contracts
import "keys.js" as Keys
import "trayMatch.js" as Match

// tray@1 from Quickshell's SystemTray (the StatusNotifierItem host), plus the
// groups set by hand, kept in the state dir. Menus are not published: the
// menu view reads them from the item itself.
TrayProvider {
    id: root

    node: "tray"

    // [{app, group}] (group "": in no group), as tray-groups.json has them,
    // never in the config: the config's groups stay the defaults.
    property var placed: []

    readonly property var items: SystemTray.items.values
    // Read only for the items' categories; the list loads in the background.
    readonly property var apps: DesktopEntries.applications.values.map(e => ({
                id: e.id,
                name: e.name,
                startupClass: e.startupClass,
                command: e.command,
                categories: e.categories
            }))

    state: {
        const keys = Keys.keys(root.items);
        return {
            items: root.items.map((i, n) => ({
                        key: keys[n],
                        id: i.id ?? "",
                        title: (i.title ?? "").replace(/\s*[\r\n]+\s*/g, " "),
                        icon: i.icon ?? "",
                        status: i.status === Status.Passive ? "passive" : i.status === Status.NeedsAttention ? "attention" : "active",
                        hasMenu: i.hasMenu,
                        onlyMenu: i.onlyMenu,
                        categories: Array.from(Match.entryFor(i, root.apps)?.categories ?? [])
                    })),
            placed: root.placed
        };
    }

    function withItem(key: string, reply: var, f: var): void {
        const i = Keys.find(root.items, key);
        if (!i)
            return root.fail(reply, "no tray item " + key);
        f(i);
    }
    onActivateRequested: (item, reply) => withItem(item, reply, i => i.activate())
    onSecondaryRequested: (item, reply) => withItem(item, reply, i => i.secondaryActivate())
    onScrollRequested: (item, delta, horizontal, reply) => withItem(item, reply, i => i.scroll(delta, horizontal))
    onPlaceRequested: (id, group, reply) => {
        const app = Match.appKey(id);
        root.write(root.placed.filter(p => p.app !== app).concat([
            {
                app: app,
                group: group
            }
        ]));
    }
    onForgetRequested: (id, reply) => {
        const app = Match.appKey(id);
        root.write(root.placed.filter(p => p.app !== app));
    }

    function parse(text: string): var {
        try {
            const v = JSON.parse(text || "{}");
            if (v?.version === 1 && typeof v.placed === "object" && v.placed !== null)
                return Object.keys(v.placed).map(k => ({
                            app: k,
                            group: String(v.placed[k])
                        }));
        } catch (e) {}
        return [];
    }

    function write(next: var): void {
        root.placed = next;
        const map = {};
        for (const p of next)
            map[p.app] = p.group;
        file.setText(JSON.stringify({
            version: 1,
            placed: map
        }, null, 2) + "\n");
    }

    // `{"version":1,"placed":{"signal":"chat"}}`, watched.
    readonly property FileView file: FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/spectra/tray-groups.json"
        blockLoading: true
        printErrors: false
        atomicWrites: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.placed = root.parse(text())
        onLoadFailed: root.placed = []
    }
}
