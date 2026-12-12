pragma Singleton

import QtQuick
import Quickshell
import "../../../../modules/calendar"
import "../../../../modules/music"
import "../../../../modules/nextcloud" as NC

// Settings › an app's accounts: what its buttons and switches do, through
// the app's own provider (AppAccounts says what shows).
//   act(app, name, id), toggleRef(ref), setSwitch(app, name, id, on)
//   canAdd(app), addText(app), canSync(app), syncAll(app)
Singleton {
    id: root

    function act(app: string, name: string, id: string): void {
        const p = AppAccounts.provider(app);
        const a = p.find(name);
        switch (id) {
        case "sync":
            MusicAccounts.sync(name);
            break;
        case "test":
            p.testAccount(name);
            break;
        case "toggle":
            MusicAccounts.setEnabled(name, a?.enabled === false);
            break;
        case "copy":
            MusicAccounts.copyConfig(a);
            break;
        case "signout":
            p.logout(name);
            break;
        case "remove":
            p.remove(name);
            break;
        }
    }
    // A reference row's switch: off removes the account using it from this
    // app (the shared account stays); on adds it again.
    function toggleRef(ref: var): void {
        if (ref.on)
            CalendarAccounts.remove(ref.name);
        else if (ref.shared)
            CalendarAccounts.add({
                kind: "nextcloud",
                name: CalendarAccounts.freeName(ref.shared),
                shared: ref.shared.name
            }, null);
    }
    function setSwitch(app: string, name: string, id: string, on: bool): void {
        if (id === "autosync")
            MusicAccounts.setAutoSync(name, on);
        else if (id === "explicit")
            Music.setExplicit(on);
        else if (id === "folders")
            on ? NC.Nextcloud.resume("") : NC.Nextcloud.pause("");
    }

    // Nextcloud holds one account: Sign in only without one.
    function canAdd(app: string): bool {
        return app !== "nextcloud" || AppAccounts.nc === null;
    }
    function addText(app: string): string {
        return app === "nextcloud" ? "Sign in" : "Add account";
    }
    function canSync(app: string): bool {
        return ["calendar", "music"].includes(app) && AppAccounts.provider(app).list.length > 0 || app === "nextcloud" && NC.Nextcloud.folders.length > 0;
    }
    function syncAll(app: string): void {
        if (app === "nextcloud")
            NC.Nextcloud.syncNow("");
        else
            AppAccounts.provider(app).syncAll();
    }
}
