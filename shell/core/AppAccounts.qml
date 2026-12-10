pragma Singleton

import Quickshell
import QtQuick

// The hosted apps (music, calendar, home) without an account, and what the
// shell shows of them then: nothing (`hide`, the default) or a quiet
// "Connect" (`[apps.<app>] no_account`, state.apps). Data only.
// The facts come from each app's own link and are bound in by the design
// (AppAccountsHost): a module never reads another module, and the daemon's
// parts can't tell "no account" from "service not answered yet".
//   music, calendar, home: {none, config} or null (not known yet)
//     none:   the app answered and has no account
//     config: an account is declared in the config ("managed by config")
//   addMusicAccount(), addCalendarAccount(), addHomeAccount(): open that
//     app's Add account (the design does it, addAsked)
Singleton {
    id: root

    readonly property var apps: ["music", "calendar", "home"]
    property var music: null
    property var calendar: null
    property var home: null

    signal addAsked(string app)

    function facts(app: string): var {
        return app === "music" ? music : app === "calendar" ? calendar : app === "home" ? home : null;
    }
    function noAccount(app: string): bool {
        return facts(app)?.none === true;
    }
    function managedByConfig(app: string): bool {
        return facts(app)?.config === true;
    }
    // "hide" | "connect".
    function mode(app: string): string {
        return Daemon.state?.apps?.[app]?.no_account === "connect" ? "connect" : "hide";
    }
    function hides(app: string): bool {
        return noAccount(app) && mode(app) === "hide";
    }
    function connects(app: string): bool {
        return noAccount(app) && mode(app) === "connect";
    }

    function addAccount(app: string): void {
        if (apps.includes(app))
            addAsked(app);
    }
    function addMusicAccount(): void {
        addAccount("music");
    }
    function addCalendarAccount(): void {
        addAccount("calendar");
    }
    function addHomeAccount(): void {
        addAccount("home");
    }
}
