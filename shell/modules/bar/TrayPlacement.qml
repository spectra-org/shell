pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../../core"
import "trayMatch.js" as Match

// Tray groups set by hand ("Move to group" in a tray item's menu): app
// key -> group name ("" = in no group), in the state dir's
// tray-groups.json (`{"version":1,"placed":{"signal":"chat"}}`), never in
// the config: the config's groups stay the defaults. Watched, so every bar
// (one per monitor) follows. Data only.
Singleton {
    id: root

    // {appKey: groupName}
    property var placed: ({})

    // Puts the item with tray id `id` into group `name` ("" = none).
    function place(id: string, name: string): void {
        const next = Object.assign({}, placed);
        next[Match.appKey(id)] = name;
        write(next);
    }
    // Back to what the config says.
    function forget(id: string): void {
        const next = Object.assign({}, placed);
        delete next[Match.appKey(id)];
        write(next);
    }
    function parse(t: string): var {
        try {
            const v = JSON.parse(t || "{}");
            return v?.version === 1 && typeof v.placed === "object" && v.placed !== null ? v.placed : {};
        } catch (e) {
            return {};
        }
    }
    function isPlaced(id: string): bool {
        return placed[Match.appKey(id)] !== undefined;
    }

    function write(next: var): void {
        placed = next;
        file.setText(JSON.stringify({
            version: 1,
            placed: next
        }, null, 2) + "\n");
    }

    FileView {
        id: file
        path: Paths.stateDir + "/tray-groups.json"
        blockLoading: true
        printErrors: false
        atomicWrites: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.placed = root.parse(text())
        onLoadFailed: root.placed = {}
    }
}
