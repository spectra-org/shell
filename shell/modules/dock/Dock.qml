pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../calendar"
import "../weather"
import "../media"
import "../home"

// Docked desktop widgets. Data only, no visuals. A widget with
// `place = "dock"` joins the edge its `position` corner is on (right
// corners: the right edge, left corners: the left edge); every docked widget
// on one edge of one monitor shares one column. A design reads the column
// (`column`), reports which sections didn't fit the monitor's height
// (`setOverflow`: those float instead) and, for a dock on the bar's edge,
// which of the bar's fillets the dock takes over (`setJoin`, read by the
// bar with `joinOf`). The floating window of a widget stays away while
// `holds` is true. `separate` is `[dock] separate`: how a dock sets its
// sections apart ("spaced", "hairline", "cards").
//
// Retracting (167): a dock on a screen that `retracts` is hidden and
// reserves nothing until the `spectra:dock` global opens the docks of the
// focused screen (`isOpen`); the bind again closes them, and with
// `stay_open = false` so does Esc or a click outside (the design calls
// `close`). Open, it reserves its column (`reserves`) or, with
// `open = "overlay"`, slides over the windows. The open screens survive a
// shell reload.
Singleton {
    id: root

    // MUST stay the first child: a Singleton hands each reloaded child the
    // old child at the same position.
    PersistentProperties {
        id: persist
        reloadableId: "spectraDock"

        // Screen name -> true: its retracting docks are open.
        property var open: ({})
    }

    readonly property string separate: ["spaced", "hairline", "cards"].includes(Daemon.state?.dock?.separate) ? Daemon.state.dock.separate : "spaced"
    readonly property string retract: ["main", "always", "never"].includes(Daemon.state?.dock?.retract) ? Daemon.state.dock.retract : "main"
    readonly property bool stayOpen: Daemon.state?.dock?.stay_open !== false
    readonly property bool overlay: Daemon.state?.dock?.open === "overlay"

    // The main monitor (the daemon's role; without one the largest screen,
    // as the widgets pick).
    readonly property string mainScreen: {
        const m = Daemon.state?.roles?.main ?? "";
        if (m !== "")
            return m;
        let best = null;
        for (const s of Quickshell.screens) {
            if (best === null || s.width * s.height > best.width * best.height)
                best = s;
        }
        return best?.name ?? "";
    }

    // The docks on this screen retract.
    function retracts(screenName: string): bool {
        return retract === "always" || (retract === "main" && screenName !== "" && screenName === mainScreen);
    }
    function isOpen(screenName: string): bool {
        return persist.open[screenName] === true;
    }
    // Hidden now: retracting and not opened.
    function retracted(screenName: string): bool {
        return retracts(screenName) && !isOpen(screenName);
    }
    // Takes its column while shown (false: open over the windows).
    function reserves(screenName: string): bool {
        return !retracts(screenName) || !overlay;
    }

    function setOpen(screenName: string, on: bool): void {
        if (isOpen(screenName) === on)
            return;
        const next = Object.assign({}, persist.open);
        if (on)
            next[screenName] = true;
        else
            delete next[screenName];
        persist.open = next;
    }
    function close(screenName: string): void {
        setOpen(screenName, false);
    }

    // The bind: the focused screen's retracting docks, if it has any.
    function toggle(): void {
        const name = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
        if (!retracts(name) || (column(name, "left").length === 0 && column(name, "right").length === 0))
            return;
        setOpen(name, !isOpen(name));
    }

    GlobalShortcut {
        appid: "spectra"
        name: "dock"
        description: "Open or close the retracting widget dock on the focused monitor"
        onPressed: root.toggle()
    }

    // The order inside one column after the corner (top corners first).
    readonly property var groups: ["calendar", "weather", "media", "home"]

    // "<group>:<screen>" -> true: did not fit, floats.
    property var overflow: ({})
    // "<screen>:<edge>" -> "top" | "bottom" | "both".
    property var joins: ({})

    // The widget config of a group (place, dock, position, size, ...).
    function conf(group: string): var {
        if (group === "calendar")
            return Calendar.widgetConf ?? {};
        if (group === "weather")
            return Weather.info.widget ?? {};
        if (group === "home")
            return Home.widget;
        return Media.info.widget ?? {};
    }

    // The group's widget shows on this screen (on, its monitor, something
    // to show: a section with nothing folds away).
    function shownOn(group: string, screenName: string): bool {
        if (group === "calendar")
            return Calendar.widgetOn(screenName) && !AppAccounts.noAccount("calendar");
        if (group === "weather")
            return Weather.widgetOn(screenName);
        if (group === "home")
            return Home.widgetOn(screenName);
        return Media.widgetOn(screenName);
    }

    // "left" | "right" | "" (the center can't dock; the daemon refuses it).
    function edgeOf(position: string): string {
        if (position.endsWith("right"))
            return "right";
        if (position.endsWith("left"))
            return "left";
        return "";
    }

    function wantsDock(group: string): bool {
        const c = conf(group);
        return c.place === "dock" && edgeOf(c.position ?? "") !== "";
    }

    // Some widget is set to dock on this edge (any screen): the design keeps
    // a dock window there.
    function configured(edge: string): bool {
        return groups.some(g => wantsDock(g) && edgeOf(conf(g).position ?? "") === edge);
    }

    // The widgets docked on one screen edge, top to bottom:
    // [{group, look: "panel" | "card", top: bool, width}] (width: the
    // configured card width, calendar by size). Overflowing ones included.
    function column(screenName: string, edge: string): var {
        const list = [];
        for (const g of groups) {
            const c = conf(g);
            if (!wantsDock(g) || edgeOf(c.position ?? "") !== edge || !shownOn(g, screenName))
                continue;
            list.push({
                group: g,
                look: c.dock === "card" ? "card" : "panel",
                top: (c.position ?? "").startsWith("top"),
                size: c.size,
                height: c.height ?? 0
            });
        }
        return list.filter(e => e.top).concat(list.filter(e => !e.top));
    }

    function setOverflow(group: string, screenName: string, over: bool): void {
        const k = group + ":" + screenName;
        if ((overflow[k] === true) === over)
            return;
        const next = Object.assign({}, overflow);
        if (over) {
            next[k] = true;
            console.info("dock: " + group + " doesn't fit the dock on " + screenName + "; it floats");
        } else {
            delete next[k];
        }
        overflow = next;
    }

    // Docked here (and fits): the floating window stays away.
    function holds(group: string, screenName: string): bool {
        return wantsDock(group) && shownOn(group, screenName) && overflow[group + ":" + screenName] !== true;
    }

    function setJoin(screenName: string, edge: string, join: string): void {
        const k = screenName + ":" + edge;
        if ((joins[k] ?? "") === join)
            return;
        const next = Object.assign({}, joins);
        if (join === "")
            delete next[k];
        else
            next[k] = join;
        joins = next;
    }

    function joinOf(screenName: string, edge: string): string {
        return joins[screenName + ":" + edge] ?? "";
    }
}
