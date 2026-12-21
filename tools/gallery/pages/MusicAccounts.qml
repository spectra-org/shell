import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"
import "../shell/designs/minimal/accounts"
import "../shell/modules/music"

// The accounts manager: the
// Accounts row at the sidebar's foot with its state, the page with the
// list and the detail; navidrome syncing (albums 1 240 of 3 410), books'
// sign-in expired (its libraries: Hypno apart from the config, Kinder
// hidden here); the add steps; other states (offline, paused, off).
Page {
    id: page

    readonly property real now: 1795000000000
    function navidrome(o) {
        return Object.assign({
            name: "navidrome",
            kind: "subsonic",
            status: "ok",
            error: null,
            media: ["music"],
            features: ["search", "playlists", "star", "scrobble", "lyrics", "similar", "cover"],
            libraries: [],
            url: "https://music.example.net",
            host: "music.example.net",
            source: "config",
            enabled: true,
            auto_sync: true,
            auth: "password",
            proxy: true,
            changed: [],
            config: "[[accounts]]\nname = \"navidrome\"\n",
            counts: {
                albums: 3410,
                artists: 1022,
                tracks: 41870,
                playlists: 38
            },
            sync: {
                status: "syncing",
                phase: "albums",
                done: 1240,
                total: 3410,
                synced_at: now - 12 * 60000,
                took_ms: 94000
            }
        }, o ?? {});
    }
    function books(o) {
        return Object.assign({
            name: "books",
            kind: "audiobookshelf",
            status: "error",
            error: "auth",
            media: ["audiobook", "podcast"],
            features: ["progress_sync", "cover"],
            libraries: [
                {
                    id: "lib-books",
                    name: "Hörbücher",
                    media: "audiobook",
                    hidden: false,
                    separate: false
                },
                {
                    id: "lib-hypno",
                    name: "Hypno",
                    media: "audiobook",
                    hidden: false,
                    separate: true
                },
                {
                    id: "lib-pods",
                    name: "Podcasts",
                    media: "podcast",
                    hidden: false,
                    separate: false
                },
                {
                    id: "lib-kinder",
                    name: "Kinder",
                    media: "audiobook",
                    hidden: true,
                    separate: false,
                    changed: true
                }
            ],
            url: "https://abs.example.net",
            host: "abs.example.net",
            source: "config",
            enabled: true,
            auto_sync: true,
            auth: "keyring_token",
            proxy: false,
            changed: ["library:lib-kinder"],
            config: "[[accounts]]\nname = \"books\"\n",
            counts: {
                books: 38,
                shows: 4,
                episodes: 212
            },
            sync: {
                status: "idle",
                synced_at: now - 3 * 3600000,
                took_ms: 41000
            }
        }, o ?? {});
    }

    Component.onCompleted: FakeMusic.use({
        abs: true,
        player: true,
        accounts: [navidrome(), books()],
        signin: {
            account: "",
            step: "browser",
            url: "https://abs.example.net/auth",
            redirect: "spectramusic://oauth"
        },
        // Its test found an Audiobookshelf with OpenID Connect only (local
        // off): the sign-in offers the browser and an API key.
        check: {
            account: "",
            step: "done",
            ok: true,
            server: "Audiobookshelf 2.30.0",
            openid: true,
            local: false,
            latency_ms: 42
        },
        layout: {
            a: FakeMusic.layout({
                nowPlaying: "bar+panel"
            }),
            b: FakeMusic.layout({
                nowPlaying: "bar+panel"
            })
        }
    })

    Column {
        spacing: Look.space.xl

        Label {
            role: "label"
            text: "MA2 + MR3 · Accounts at the sidebar's foot (\"1 problem\"); books first (sign-in expired), navidrome syncing in the list"
        }
        MusicAppWin {
            place: "a"
            app.router.stack: [
                {
                    view: "accounts"
                }
            ]
        }
        Label {
            role: "label"
            text: "MR3 · navidrome picked: the sync with its phase and progress, Stop"
        }
        MusicAppWin {
            id: second
            place: "b"
            app.router.stack: [
                {
                    view: "accounts"
                }
            ]
            Component.onCompleted: Qt.callLater(() => {
                const host = find(second, "MusicAccountsPage");
                if (host)
                    host.selected = "navidrome";
            })
        }
        Label {
            role: "label"
            text: "AA1 · 1 kind · 2 Subsonic server · 3 Audiobookshelf (its test: OpenID Connect only, no user and password): waiting for the browser"
        }
        Row {
            spacing: Look.space.lg

            Repeater {
                model: [
                    {
                        step: 1,
                        kind: "subsonic"
                    },
                    {
                        step: 2,
                        kind: "subsonic"
                    },
                    {
                        step: 3,
                        kind: "audiobookshelf"
                    }
                ]

                Surface {
                    id: pane
                    required property var modelData
                    width: 640
                    height: 620
                    level: "high"
                    bordered: false
                    MusicAccountAdd {
                        anchors.fill: parent
                        anchors.margins: Look.space.xl
                        kind: pane.modelData.kind
                        step: pane.modelData.step
                        busy: pane.modelData.step === 3
                    }
                }
            }
        }
        Label {
            role: "label"
            text: "States · list rows: ok, syncing, sign-in expired, proxy refused, offline, paused, off"
        }
        Surface {
            width: 320
            height: stateRows.height + 2 * Look.space.sm
            level: "high"
            bordered: false
            Column {
                id: stateRows
                x: Look.space.sm
                y: Look.space.sm
                width: parent.width - 2 * Look.space.sm
                Repeater {
                    model: [page.navidrome({
                            sync: {
                                status: "idle",
                                synced_at: page.now - 3 * 60000
                            }
                        }), page.navidrome(), page.books(), page.navidrome({
                            status: "error",
                            error: "proxy_auth",
                            sync: {
                                status: "idle"
                            }
                        }), page.navidrome({
                            status: "offline",
                            error: "network",
                            sync: {
                                status: "idle"
                            }
                        }), page.navidrome({
                            auto_sync: false,
                            sync: {
                                status: "idle",
                                synced_at: page.now - 2 * 86400000
                            }
                        }), page.books({
                            enabled: false,
                            status: "off"
                        })]
                    AccountRow {
                        provider: MusicAccounts
                        required property var modelData
                        width: stateRows.width
                        account: modelData
                    }
                }
            }
        }
        Label {
            role: "label"
            text: "Test connection (round 3) · passed, no credentials, Audiobookshelf without OpenID, TLS, login page in front, wrong password, testing"
        }
        Surface {
            width: 560
            height: checks.height + 2 * Look.space.lg
            level: "high"
            bordered: false
            Column {
                id: checks
                x: Look.space.lg
                y: Look.space.lg
                width: parent.width - 2 * Look.space.lg
                spacing: Look.space.sm
                Repeater {
                    model: [[
                            {
                                step: "done",
                                ok: true,
                                server: "Navidrome 0.55.2",
                                open_subsonic: true,
                                latency_ms: 42
                            },
                            "subsonic"], [
                            {
                                step: "done",
                                ok: true,
                                warn: "unchecked",
                                server: "Navidrome 0.55.2",
                                open_subsonic: true,
                                latency_ms: 38
                            },
                            "subsonic"], [
                            {
                                step: "done",
                                ok: true,
                                warn: "no_openid",
                                server: "Audiobookshelf 2.17.5",
                                latency_ms: 61
                            },
                            "audiobookshelf"], [
                            {
                                step: "done",
                                ok: false,
                                problem: "tls",
                                latency_ms: 12
                            },
                            "subsonic"], [
                            {
                                step: "done",
                                ok: false,
                                problem: "login_page",
                                latency_ms: 30
                            },
                            "subsonic"], [
                            {
                                step: "done",
                                ok: false,
                                problem: "auth",
                                server: "Navidrome 0.55.2",
                                latency_ms: 40
                            },
                            "subsonic"], [
                            {
                                step: "checking"
                            },
                            "subsonic"]]
                    AccountCheckResult {
                        required property var modelData
                        width: checks.width
                        line: MusicAccounts.checkLine(modelData[0], modelData[1])
                    }
                }
            }
        }
        Label {
            role: "label"
            text: "106 · managed by music.toml, fresh install: Sign in needed (locks on its fields) · an account moved into the app"
        }
        Row {
            spacing: Look.space.lg

            Repeater {
                model: [page.navidrome({
                        status: "error",
                        error: "no_password",
                        login: "needed",
                        locked: ["name", "kind", "url", "username"],
                        managed_by: "music.toml",
                        counts: {},
                        sync: {
                            status: "idle"
                        }
                    }), page.navidrome({
                        source: "app",
                        adopted: true,
                        proxy: false,
                        sync: {
                            status: "idle",
                            synced_at: page.now - 5 * 60000,
                            took_ms: 32000
                        }
                    })]
                Surface {
                    id: det
                    required property var modelData
                    width: 640
                    height: 560
                    level: "high"
                    bordered: false
                    MusicAccountDetail {
                        anchors.fill: parent
                        anchors.margins: Look.space.xl
                        account: det.modelData
                    }
                }
            }
        }
    }

    // The first item of type `name` under `item` (depth first).
    function find(item, name) {
        for (const c of item.children ?? []) {
            if (String(c).startsWith(name))
                return c;
            const f = find(c, name);
            if (f)
                return f;
        }
        return null;
    }
}
