pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "pages.js" as Pages

// The settings window's data (178). Data only. Opened by `spectra settings
// [page]` and the launcher rows (through the daemon's state.settings), and
// spectra:settings. The apps present are bound in by the design.
//   open, page: shown, and on which page (one of `rows`)
//   apps: {music, calendar, home, nextcloud, vault}: present
//   sharing: a share is on (the account pages hide)
//   query: the rail's search; rows: the rail's rows it matches
//   show(page), close(), toggle(), goTo(id), words(id)
//   request(page): open it through the daemon (the bar's foot rows)
Singleton {
    id: root

    property bool open: false
    property string page: "wifi"
    property var apps: ({})
    property string query: ""
    // A share is on: the account pages hide (users and servers).
    readonly property bool sharing: Daemon.state?.share_hold === true || (Daemon.state?.modes ?? []).includes("sharing")

    readonly property bool fingerprints: Daemon.state?.fingerprint?.enable === true
    readonly property var allRows: Pages.rows({
        fingerprints: fingerprints,
        apps: apps
    })
    readonly property var rows: Pages.match(allRows, query)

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
        open = true;
    }
    // The way `spectra settings [page]` opens it: the daemon bumps
    // state.settings.open (null: the page last open).
    function request(id: var): void {
        Daemon.send({
            type: "settings",
            page: id || null
        });
    }
    function close(): void {
        open = false;
        query = "";
    }
    function toggle(): void {
        if (open)
            close();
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
            const n = Daemon.state?.settings?.open;
            if (!Daemon.live || n === undefined)
                return;
            if (root.seenOpen >= 0 && n !== root.seenOpen)
                Qt.callLater(root.show, Daemon.state.settings.page ?? null);
            root.seenOpen = n;
        }
        function onLiveChanged() {
            root.seenOpen = Daemon.live ? (Daemon.state?.settings?.open ?? -1) : -1;
        }
    }

    GlobalShortcut {
        appid: "spectra"
        name: "settings"
        description: "Open or close the settings window"
        onPressed: root.toggle()
    }
}
