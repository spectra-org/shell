pragma Singleton

import Quickshell
import QtQuick

// The accounts the Settings page's account states show (178 AC2 + AS1),
// as each app's service sends them: Calendar using the shared Nextcloud
// account (alice@cloud.example.org, FakeServices.nextcloudInfo) beside its
// own CalDAV one, two music servers, one Home Assistant. Names, users and
// servers are private (FakeServices.privateTexts).
Singleton {
    readonly property real now: Date.now() / 1000
    readonly property var privateTexts: ["family-dav", "dav.example.net", "jukebox", "navidrome.example.org", "attic-books", "books.example.org", "ha-house", "ha.example.org"]

    // <state>/spectra/accounts.json: the one shared Nextcloud account.
    readonly property var shared: [
        {
            name: "nextcloud",
            kind: "nextcloud",
            url: "https://cloud.example.org",
            user: "alice",
            display_name: "Alice"
        }
    ]
    function cal(name: string, n: int): var {
        const out = [];
        for (let i = 0; i < n; i++)
            out.push({
                id: name + i,
                name: name + " " + i,
                color: "sky",
                enable: true
            });
        return out;
    }
    readonly property var calendarShared: ({
            name: "cloud",
            kind: "nextcloud",
            shared: "nextcloud",
            url: "",
            host: "",
            status: "ok",
            error: null,
            login: "ok",
            auth: "shared",
            source: "app",
            locked: [],
            last_sync: now - 120,
            calendars: cal("cloud", 3)
        })
    readonly property var calendarOwn: ({
            name: "family-dav",
            kind: "caldav",
            url: "https://dav.example.net/cal/",
            host: "dav.example.net",
            status: "ok",
            error: null,
            login: "ok",
            auth: "password",
            source: "app",
            locked: [],
            last_sync: now - 300,
            calendars: cal("family", 1)
        })
    function calendar(v: string): var {
        return v === "calendar-unused" ? [calendarOwn] : [calendarShared, calendarOwn];
    }

    function music(v: string): var {
        const ms = Date.now();
        return [
            {
                name: "jukebox",
                kind: "subsonic",
                url: "https://navidrome.example.org",
                host: "navidrome.example.org",
                status: v === "music-rejected" ? "error" : "ok",
                error: v === "music-rejected" ? "auth" : null,
                auth: "password",
                source: "app",
                enabled: true,
                auto_sync: true,
                media: ["music"],
                features: [],
                counts: {
                    albums: 211,
                    tracks: 2418
                },
                sync: {
                    status: "",
                    synced_at: ms - (v === "music-rejected" ? 86400000 : 3600000)
                }
            },
            {
                name: "attic-books",
                kind: "audiobookshelf",
                url: "https://books.example.org",
                host: "books.example.org",
                status: "ok",
                error: null,
                auth: "browser",
                source: "app",
                enabled: true,
                auto_sync: false,
                media: ["books"],
                features: [],
                counts: {
                    books: 37
                },
                sync: {
                    status: "",
                    synced_at: ms - 7200000
                }
            }
        ];
    }

    function home(v: string): var {
        return v === "home-empty" ? [] : [
            {
                name: "ha-house",
                kind: "homeassistant",
                url: "https://ha.example.org",
                host: "ha.example.org",
                status: "ok",
                error: null,
                login: "ok",
                auth: "browser",
                source: "app",
                active: true,
                locked: []
            }
        ];
    }
}
