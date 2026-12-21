pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "placement.js" as P
import "../../core"

// Where desktop widgets sit. Data only, no visuals. A design puts in
// one request per widget instance (`set`) and reads back where it goes
// (`at`). The rules are in placement.js; this file feeds it Hyprland's
// monitors and windows (geometry and workspace only: window titles are never
// read) and commits a new placement once the windows have settled (250 ms
// without a change, 500 ms after a move), so dragging a window doesn't make a
// widget jump.
Singleton {
    id: root

    // id -> {group, home, spot, w, h, margin, follow, candidates}
    property var requests: ({})
    // id -> {monitor, spot, moved}; moved: it was placed elsewhere before
    // this commit (a design slides it over instead of just showing it).
    property var placed: ({})

    // Hyprland's events cover windows opening, closing, changing workspace,
    // floating or fullscreen, focus, workspaces and monitors; nothing is sent
    // when a window is dragged or resized, or a tiled layout changes by key.
    // So an event refreshes (debounced) and polls fast for a short burst (a
    // new window gets its size a moment after it opens); at rest a slow poll
    // runs only while a shown workspace has windows (an empty desk changes
    // only through an event); a change seen polls fast until it settles.
    // Battery mode (166): a slower rest poll; widgets move a little later.
    readonly property int restPoll: (Daemon.state?.power?.battery_mode ?? false) ? 5000 : 2000
    readonly property int fastPoll: 100
    readonly property int debounceMs: 100
    readonly property int burstMs: 500
    readonly property int settleMs: 250
    // After windows only moved (a drag: the same windows and sizes) it waits
    // longer, so a hand that pauses mid-drag doesn't send widgets around.
    readonly property int moveSettleMs: 500

    readonly property bool following: Object.keys(requests).some(k => requests[k].follow !== "off")

    property string lastSig: ""
    // Some shown workspace has windows (as of the last check).
    property bool deskBusy: true
    readonly property bool hot: burst.running || settle.running
    // SPECTRA_PLACEMENT_DEBUG=1 logs each new placement (ids, monitors, spots).
    readonly property bool debug: Quickshell.env("SPECTRA_PLACEMENT_DEBUG") === "1"

    // Put in, change or (req null) take out the request `id` ("<group>:<home>").
    function set(id: string, req: var): void {
        const had = id in requests;
        if (!req && !had)
            return;
        if (req && had && JSON.stringify(requests[id]) === JSON.stringify(req))
            return;
        const next = Object.assign({}, requests);
        if (req)
            next[id] = req;
        else
            delete next[id];
        requests = next;
        Qt.callLater(root.commit);
    }

    // The instance of `group` placed on `screenName`: {id, spot, moved} or null.
    function at(group: string, screenName: string): var {
        const prefix = group + ":";
        for (const id in requests) {
            if (!id.startsWith(prefix))
                continue;
            const p = placed[id] ?? {
                monitor: requests[id].home,
                spot: requests[id].spot,
                moved: false
            };
            if (p.monitor === screenName)
                return {
                    id: id,
                    spot: p.spot,
                    moved: p.moved
                };
        }
        return null;
    }

    function isPlaced(id: string): bool {
        return id in requests;
    }

    // What placement.js needs, from Quickshell and Hyprland.
    function monitors(): var {
        const hyprByName = {};
        for (const m of Hyprland.monitors.values)
            hyprByName[m.name] = m;
        const wins = Hyprland.toplevels.values.map(t => {
            const o = t.lastIpcObject ?? {};
            return {
                ws: o.workspace?.id,
                hidden: !!o.hidden || o.mapped === false,
                at: o.at,
                size: o.size
            };
        }).filter(w => !w.hidden && w.at && w.size);
        return Quickshell.screens.map(s => {
            const h = hyprByName[s.name];
            const ws = h?.activeWorkspace?.id;
            const special = (h?.lastIpcObject?.specialWorkspace?.name ?? "") !== "";
            return {
                name: s.name,
                x: s.x,
                y: s.y,
                w: s.width,
                h: s.height,
                reserved: h?.lastIpcObject?.reserved ?? [0, 0, 0, 0],
                special: special,
                windows: ws === undefined ? [] : wins.filter(w => w.ws === ws).map(w => ({
                            x: w.at[0],
                            y: w.at[1],
                            w: w.size[0],
                            h: w.size[1]
                        }))
            };
        });
    }

    function commit(): void {
        const ids = Object.keys(requests);
        const widgets = ids.map(id => Object.assign({
                id: id
            }, requests[id]));
        const got = P.place(widgets, monitors(), placed);
        const next = {};
        for (const id of ids) {
            const before = placed[id];
            const now = got[id];
            const same = before && before.monitor === now.monitor && before.spot === now.spot;
            next[id] = {
                monitor: now.monitor,
                spot: now.spot,
                moved: same ? before.moved : !!before
            };
        }
        if (JSON.stringify(next) !== JSON.stringify(placed)) {
            if (debug)
                console.log("placement: " + JSON.stringify(next));
            placed = next;
        }
    }

    // A change resets the settle time; the placement is committed once
    // nothing changed for settleMs (moveSettleMs after a move).
    function check(): void {
        const sig = JSON.stringify(monitors());
        if (sig === lastSig)
            return;
        const before = lastSig === "" ? null : JSON.parse(lastSig);
        const now = JSON.parse(sig);
        lastSig = sig;
        deskBusy = now.some(m => m.special || m.windows.length > 0);
        settle.interval = before !== null && P.onlyMoved(before, now) ? moveSettleMs : settleMs;
        settle.restart();
    }

    function refresh(): void {
        Hyprland.refreshToplevels();
        Hyprland.refreshMonitors();
    }

    // Refresh now and look closely for a moment.
    function kick(): void {
        refresh();
        burst.restart();
    }

    onFollowingChanged: if (following)
        kick()

    // Each tick checks the last answer, then asks again (monitors too: a
    // panel's reserved space changes without an event).
    Timer {
        id: poll
        interval: root.hot ? root.fastPoll : root.restPoll
        repeat: true
        running: root.following && (root.hot || root.deskBusy)
        onTriggered: {
            root.check();
            root.refresh();
        }
    }

    Timer {
        id: burst
        interval: root.burstMs
        // The burst's last answer is checked too.
        onTriggered: root.check()
    }

    Timer {
        id: settle
        interval: root.settleMs
        onTriggered: root.commit()
    }

    Timer {
        id: debounce
        interval: root.debounceMs
        onTriggered: root.kick()
    }

    Connections {
        target: Hyprland
        enabled: root.following

        function onRawEvent(event) {
            switch (event.name) {
            case "openwindow":
            case "activewindow":
            case "activewindowv2":
            case "minimized":
            case "pin":
            case "togglegroup":
            case "moveintogroup":
            case "moveoutofgroup":
            case "configreloaded":
            case "closewindow":
            case "movewindow":
            case "movewindowv2":
            case "changefloatingmode":
            case "fullscreen":
            case "workspace":
            case "workspacev2":
            case "activespecial":
            case "activespecialv2":
            case "moveworkspace":
            case "moveworkspacev2":
            case "focusedmon":
            case "focusedmonv2":
            case "monitoradded":
            case "monitoraddedv2":
            case "monitorremoved":
            case "monitorremovedv2":
                if (!debounce.running)
                    debounce.start();
                break;
            }
        }
    }
}
