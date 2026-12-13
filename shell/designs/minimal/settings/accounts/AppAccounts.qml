pragma Singleton

import QtQuick
import Quickshell
import "../../../../modules/settings"
import "../../../../modules/calendar"
import "../../../../modules/music"
import "../../../../modules/home"
import "../../../../modules/vault"
import "../../../../modules/nextcloud" as NC

// Settings › an app's accounts (178 AC2 + AS1), read from each app's own
// provider (CalendarAccounts, MusicAccounts, HomeAccounts,
// NextcloudAccounts): the cards, the reference rows, the switches, the
// rail's dot (AccountActions: what the buttons do). A shared account (accounts.json) has one
// owner, the app of its kind: its card shows only there, with "Also used
// by"; an app using it shows a reference row instead. While sharing, names
// and servers go; states and actions stay.
//   cards(app), refs(app), switches(app), dot(app) ("ok" | "error" | "off")
//   provider(app), nc: the shared Nextcloud account (its owner's view)
Singleton {
    id: root

    readonly property bool hide: Settings.sharing
    readonly property var names: ({
            nextcloud: "Nextcloud",
            calendar: "Calendar",
            music: "Music",
            home: "Home"
        })

    // The shared Nextcloud account, as its owner sees it (null: none).
    readonly property var nc: NC.NextcloudAccounts.account
    readonly property bool ncRejected: nc !== null && NC.NextcloudAccounts.needsSignIn(nc)

    function provider(app: string): var {
        switch (app) {
        case "nextcloud":
            return NC.NextcloudAccounts;
        case "calendar":
            return CalendarAccounts;
        case "music":
            return MusicAccounts;
        case "home":
            return HomeAccounts;
        }
        return null;
    }
    function hostOf(url: string): string {
        return (url ?? "").replace(/^[a-z]+:\/\//, "").replace(/[/?#:].*$/, "");
    }
    function plural(n: int, one: string, many: string): string {
        return n + " " + (n === 1 ? one : many);
    }
    function calendarsOf(a: var): int {
        return (a?.calendars ?? []).filter(c => c.enable !== false).length;
    }
    // Calendar's accounts that use a shared account (its `shared` name).
    readonly property var calUsing: CalendarAccounts.list.filter(a => (a.shared ?? "") !== "")

    // The state line: the last test of this account, else the provider's.
    function lineOf(app: string, a: var): var {
        const p = provider(app);
        const c = p.check?.account === a.name ? p.check : null;
        if (c)
            return c.step !== "done" ? {
                text: "Testing the connection…",
                tone: "primary",
                icon: "network_check"
            } : c.ok ? {
                text: "Connection works",
                tone: "",
                icon: "check_circle"
            } : {
                text: p.checkLine(c, a.kind ?? "")?.text ?? "The test failed",
                tone: "error",
                icon: "error"
            };
        if (app === "nextcloud") {
            if (a.login === "expired")
                return {
                    text: "Password rejected",
                    tone: "error",
                    icon: "error"
                };
            if (a.login === "needed" || a.status === "offline" || a.status === "error")
                return p.stateOf(a);
            return {
                text: "Signed in",
                tone: "",
                icon: ""
            };
        }
        return p.stateOf(a);
    }
    function meta(app: string, a: var): string {
        switch (app) {
        case "nextcloud":
            return NC.Nextcloud.folders.length > 0 ? plural(NC.Nextcloud.folders.length, "folder", "folders") + " syncing" : "";
        case "calendar":
            return plural(calendarsOf(a), "calendar", "calendars");
        case "music":
            return MusicAccounts.counts(a).slice(0, 2).map(c => c.text).join(" · ");
        case "home":
            return a.active === false ? "waits: Home uses the first account" : "";
        }
        return "";
    }
    function kindName(app: string, kind: string): string {
        if (app === "home")
            return "Home Assistant";
        if (app === "nextcloud")
            return "Nextcloud";
        return provider(app).kindName(kind);
    }

    // Everything but the fix (the card's button) and the switches.
    function actions(app: string, a: var): var {
        const out = [];
        const file = ["file", "api_key", "password_file"].includes(a.auth ?? "");
        const fix = provider(app).needsSignIn(a);
        if (app === "music")
            out.push({
                id: "sync",
                text: "Sync now",
                icon: "sync"
            });
        if (app !== "nextcloud")
            out.push({
                id: "test",
                text: "Test connection",
                icon: "network_check"
            });
        if (app === "music")
            out.push({
                id: "toggle",
                text: a.enabled === false ? "Turn on" : "Turn off",
                icon: "power_settings_new"
            });
        if (app === "music" && a.source === "app" && !hide)
            out.push({
                id: "copy",
                text: "Copy config",
                icon: "content_copy"
            });
        if (!file && !fix && a.login !== "needed")
            out.push({
                id: "signin",
                text: "Sign in again",
                icon: "login"
            });
        if (app === "nextcloud" && !file)
            out.push({
                id: "signout",
                text: "Sign out everywhere",
                icon: "logout"
            });
        else if (!file && a.login !== "needed" && a.source !== "app")
            out.push({
                id: "signout",
                text: "Sign out",
                icon: "logout"
            });
        if (app !== "nextcloud" && a.source === "app")
            out.push({
                id: "remove",
                text: "Remove",
                icon: "delete"
            });
        return out;
    }

    // "Also used by": the apps using the owner's account.
    function uses(a: var): var {
        return (a.used_by ?? []).map(n => n === "calendar" ? {
                icon: "calendar_month",
                text: "Calendar · " + plural(calUsing.reduce((s, c) => s + calendarsOf(c), 0), "calendar", "calendars")
            } : {
                icon: "apps",
                text: n.charAt(0).toUpperCase() + n.slice(1)
            });
    }
    // What signing the owner's account out stops, per app.
    function losses(a: var): var {
        const n = NC.Nextcloud.folders.length;
        const out = [
            {
                icon: "cloud",
                title: "Nextcloud",
                text: n > 0 ? plural(n, "folder stops", "folders stop") + " syncing; the files stay on disk" : "the folder sync stops"
            }
        ];
        for (const u of a.used_by ?? [])
            out.push(u === "calendar" ? {
                icon: "calendar_month",
                title: "Calendar",
                text: plural(calUsing.reduce((s, c) => s + calendarsOf(c), 0), "calendar stops", "calendars stop") + " syncing; the events stay until you remove the account"
            } : {
                icon: "apps",
                title: u.charAt(0).toUpperCase() + u.slice(1),
                text: "stops using it"
            });
        return out;
    }

    function cards(app: string): var {
        const p = provider(app);
        if (!p)
            return [];
        const own = app === "calendar" ? p.list.filter(a => (a.shared ?? "") === "") : p.list;
        return own.map(a => {
            const fix = p.needsSignIn(a);
            const host = app === "nextcloud" ? a.host ?? hostOf(a.url) : a.host ?? "";
            return {
                name: a.name,
                account: a,
                icon: p.kindIcon(a.kind ?? ""),
                tertiary: p.kindTertiary(a.kind ?? ""),
                title: hide ? "Hidden while sharing" : app === "nextcloud" ? a.user || a.name : a.name,
                sub: kindName(app, a.kind ?? "") + (hide || host === "" ? "" : " · " + host),
                line: lineOf(app, a),
                meta: meta(app, a),
                fix: fix ? (a.login === "needed" ? "Sign in" : "Sign in again") : "",
                actions: actions(app, a),
                uses: app === "nextcloud" && a.shared ? uses(a) : [],
                losses: app === "nextcloud" ? losses(a) : [],
                confirmTitle: hide || host === "" ? "Sign out everywhere?" : "Sign out of " + host + "?",
                switches: app === "music" ? [
                    {
                        id: "autosync",
                        text: "Sync automatically",
                        hint: "at start and every refresh",
                        checked: a.auto_sync !== false
                    }
                ] : []
            };
        });
    }

    // Calendar's rows for the shared Nextcloud account: one per account
    // using it, or one switched off while it uses none.
    function refs(app: string): var {
        if (app !== "calendar")
            return [];
        const who = s => hide || !s ? "" : (s.user ? s.user + "@" : "") + hostOf(s.url);
        const out = calUsing.map(a => {
            const s = CalendarAccounts.sharedOf(a);
            const gone = s === null;
            const bad = !gone && (ncRejected || CalendarAccounts.needsSignIn(a));
            const n = plural(calendarsOf(a), "calendar", "calendars");
            return {
                name: a.name,
                on: true,
                error: gone || bad,
                title: gone ? "Your shared Nextcloud account is gone" : bad ? "Your Nextcloud account was rejected" : "Uses your Nextcloud account",
                who: gone || bad ? "" : who(s),
                sub: gone ? "Turn it off here, or sign in to Nextcloud again" : bad ? n + " can't sync until you sign in again in Nextcloud" : n + " · " + CalendarAccounts.stateOf(a).text.replace(/ · your Nextcloud account$/, "") + " · signed in and out in Nextcloud",
                button: gone ? "" : bad ? "Fix in Nextcloud" : "Open",
                owner: "nextcloud"
            };
        });
        const s = CalendarAccounts.shared;
        if (out.length === 0 && s !== null)
            out.push({
                name: "",
                on: false,
                error: false,
                title: "Your Nextcloud account",
                who: who(s),
                sub: "not used in Calendar: on adds its calendars",
                button: "Open",
                owner: "nextcloud",
                shared: s
            });
        return out;
    }

    // The app's switches for all its accounts.
    function switches(app: string): var {
        if (app === "music" && MusicAccounts.list.some(a => a.kind === "audiobookshelf"))
            return [
                {
                    id: "explicit",
                    text: "Show explicit books and podcasts",
                    hint: "every account",
                    checked: Music.explicitShown
                }
            ];
        if (app === "nextcloud" && nc !== null && NC.Nextcloud.folders.length > 0)
            return [
                {
                    id: "folders",
                    text: "Sync folders",
                    hint: "off: every folder pauses",
                    checked: NC.Nextcloud.overall !== "paused"
                }
            ];
        return [];
    }

    // The rail's dot: off without an account, error when one needs you
    // (Calendar too while the shared account it uses is rejected).
    function dot(app: string): string {
        if (app === "vault")
            return (VaultLink.vault?.accounts ?? []).length > 0 ? "ok" : "off";
        const p = provider(app);
        if (!p)
            return "";
        if (p.list.length === 0)
            return app === "calendar" && CalendarAccounts.shared !== null ? "ok" : "off";
        if (p.problems.length > 0 || app === "calendar" && ncRejected && calUsing.length > 0)
            return "error";
        return p.list.every(a => a.enabled === false) ? "off" : "ok";
    }
}
