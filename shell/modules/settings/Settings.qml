pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import "../../core"
import "pages.js" as Pages
import "search.js" as Search

// The settings window's data (178). Data only. Opened by `spectra settings
// [page]` and the launcher rows (through the daemon's state.settings_window), and
// spectra:settings. The apps present are bound in by the design.
//   open, page: shown, and on which page (one of `rows`)
//   apps: {music, calendar, home, nextcloud, vault}: present
//   sharing: a share is on (the account pages hide)
//   query: the rail's search; rows: the rail's pages; results: the
//       search's rows (pages, items, config options; search.js)
//   sources: {networks, bluetooth, devices, accounts} the items come
//       from (bound by the design)
//   expanded: the result (an option no present page shows) open in place
//   hit: the config option a result opened ({f, k}), its row tinted
//   index: options.json (generated from the Rust config types)
//   configRows(page): a page's read-only rows (search.js rows())
//   optionRow(hit): one option's read-only row (an inline result)
//   pick(id): open a rail row or a result
//   show(page), close(), toggle(), goTo(id), words(id)
//   windowRaise, windowToggle: asked while open (the window answers: it
//               comes here; focused, toggle closes it)
//   request(page): open it through the daemon (the bar's foot rows)
Singleton {
    id: root

    property bool open: false
    signal windowRaise
    signal windowToggle
    property string page: "wifi"
    property var apps: ({})
    property string query: ""
    // A share is on: the account pages hide (users and servers).
    readonly property bool sharing: Daemon.state?.share_hold === true || (Daemon.state?.modes ?? []).includes("sharing")

    // Fingerprints only with a reader fprintd sees (the daemon asks at start).
    readonly property bool fingerprints: Daemon.state?.fingerprint?.enable === true && Daemon.state?.fingerprint?.reader === "ready"
    readonly property var allRows: Pages.rows({
        fingerprints: fingerprints,
        displays: Daemon.state?.displays?.enable === true,
        apps: apps
    })
    readonly property var rows: allRows
    property string picked: ""
    property var sources: ({})
    property var hit: null
    property string expanded: ""
    property var index: null
    readonly property var results: query.trim() === "" ? [] : Search.results(query, allRows, Search.items(sources), index, sharing)
    // The daemon's view of config.toml; its source decides how a row names
    // the option (Nix or TOML).
    readonly property var configSet: Daemon.state?.settings_window?.config ?? null
    readonly property string configSource: Daemon.state?.settings_window?.source ?? ""

    function configRows(id: string): var {
        return Search.rows(id, index, configSet, configSource, sharing, hit);
    }
    function optionRow(hit: var): var {
        return Search.optionRow(hit, index, configSet, configSource, sharing);
    }
    function pick(id: string): void {
        if (id === "")
            return;
        picked = id;
        const r = results.find(x => x.id === id);
        if (!r) {
            hit = null;
            goTo(id);
            return;
        }
        // An option no present page shows opens in place, under its hit.
        if (r.option && r.page === "") {
            expanded = expanded === id ? "" : id;
            return;
        }
        hit = r.option ?? null;
        goTo(r.page);
    }

    function words(id: string): var {
        return Pages.words(id);
    }
    function goTo(id: string): void {
        page = Pages.resolve(id, allRows);
    }
    function show(id: var): void {
        if (id)
            goTo(id);
        else
            goTo(page);
        if (open)
            windowRaise();
        else
            open = true;
    }
    // The way `spectra settings [page]` opens it: the daemon bumps
    // state.settings_window.open (null: the page last open).
    function request(id: var): void {
        Daemon.send({
            type: "settings",
            page: id || null
        });
    }
    function close(): void {
        open = false;
        query = "";
        hit = null;
        expanded = "";
    }
    function toggle(): void {
        if (open)
            windowToggle();
        else
            show(null);
    }

    // A page that went (an app's service stopped) leaves for the first.
    onAllRowsChanged: goTo(page)

    // `spectra settings` and the launcher rows bump `open`: a change within
    // one connection opens the window (the first live state is only the
    // count so far).
    property int seenOpen: -1
    Connections {
        target: Daemon
        function onStateChanged() {
            const n = Daemon.state?.settings_window?.open;
            if (!Daemon.live || n === undefined)
                return;
            if (root.seenOpen >= 0 && n !== root.seenOpen)
                Qt.callLater(root.show, Daemon.state.settings_window.page ?? null);
            root.seenOpen = n;
        }
        function onLiveChanged() {
            root.seenOpen = Daemon.live ? (Daemon.state?.settings_window?.open ?? -1) : -1;
        }
    }

    FileView {
        path: decodeURIComponent(Qt.resolvedUrl("options.json").toString().replace(/^file:\/\//, ""))
        // Ready before the first search or a hit picked at once.
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                root.index = JSON.parse(text());
            } catch (e) {
                console.warn("settings: options.json:", e);
            }
        }
    }

    GlobalShortcut {
        appid: "spectra"
        name: "settings"
        description: "Open or close the settings window"
        onPressed: root.toggle()
    }
}
