//@ pragma UseQApplication
import Quickshell
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/modules/music"
import "pages"

// Accounts probe: switching a library mode must not lag or move the UI. The
// real MusicApp on the Accounts page (books selected, its detail scrolled),
// then Podcasts set to Hidden two ways:
//   restart: the library side restarts (state: connecting, no libraries,
//            no spaces), sends `hello` (every list asked again), the new
//            state 300 ms later;
//   inplace: one state with the library's new flags and a new spoken rev.
// Per way one ACCT line: frames over 50 ms (llvmpipe: every frame is ~40 ms) and the longest in the 1.5 s
// after the click, ms until nothing moved any more (sidebar, list, detail),
// whether the account rows were rebuilt, the detail's scroll kept, and how
// many places the sidebar's Accounts row was seen at.
// Run through run.sh (isolated: private Xvfb, no D-Bus, no daemon).
ShellRoot {
    id: root

    readonly property real now: 1795000000000
    function libs(podcasts: string): var {
        return [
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
                hidden: podcasts === "hidden",
                separate: podcasts === "apart",
                changed: podcasts !== "mixed"
            }
        ];
    }
    function accounts(podcasts: string, restarting: bool): var {
        const nd = {
            name: "navidrome",
            kind: "subsonic",
            status: restarting ? "connecting" : "ok",
            error: null,
            media: restarting ? [] : ["music"],
            features: [],
            libraries: [],
            url: "https://music.example.net",
            host: "music.example.net",
            source: "config",
            enabled: true,
            auto_sync: true,
            auth: "password",
            proxy: false,
            changed: [],
            config: "",
            counts: {
                albums: 3410,
                artists: 1022,
                tracks: 41870,
                playlists: 38
            },
            sync: {
                status: "idle",
                synced_at: now - 600000,
                took_ms: 9000
            }
        };
        const bk = {
            name: "books",
            kind: "audiobookshelf",
            status: restarting ? "connecting" : "ok",
            error: null,
            media: restarting ? [] : ["audiobook", "podcast"],
            features: [],
            libraries: restarting ? [] : libs(podcasts),
            url: "https://abs.example.net",
            host: "abs.example.net",
            source: "config",
            enabled: true,
            auto_sync: true,
            auth: "keyring_token",
            proxy: false,
            changed: podcasts === "mixed" ? [] : ["library:lib-pods"],
            config: "",
            counts: {
                books: 38,
                shows: 4,
                episodes: 212
            },
            sync: {
                status: "idle",
                synced_at: now - 600000,
                took_ms: 4000
            }
        };
        return [nd, bk];
    }
    function info(podcasts: string, restarting: bool, rev: int): var {
        const i = FakeMusic.info({
            abs: true,
            player: true,
            accounts: accounts(podcasts, restarting),
            spokenInfo: restarting ? {} : {
                explicit: "hide",
                explicit_config: "hide",
                books: 38,
                shows: podcasts === "hidden" ? 0 : 4,
                rev: rev,
                spaces: [
                    {
                        id: "lib-hypno",
                        name: "Hypno",
                        account: "books",
                        media: "audiobook",
                        count: 4
                    }
                ]
            }
        });
        if (restarting)
            i.status = "connecting";
        return i;
    }

    TypeWalk {
        id: walk
    }
    component TypeWalk: QtObject {
        function all(item: var, name: string, out: var): var {
            if (!item)
                return out;
            if (String(item).startsWith(name))
                out.push(item);
            for (const c of item.children ?? [])
                all(c, name, out);
            if (item.contentItem && item.contentItem !== item)
                for (const c of item.contentItem.children ?? [])
                    all(c, name, out);
            return out;
        }
        function first(item: var, name: string): var {
            return all(item, name, [])[0] ?? null;
        }
    }

    // --- frames and movement --------------------------------------------------
    property bool recording: false
    property real applyMs: 0
    property var frames: []
    property string sig: ""
    property real lastMove: 0
    property var rowYs: ({})
    function signature(): string {
        const nav = walk.first(win.app, "MusicAccountsNavRow");
        const det = walk.first(win.app, "MusicAccountDetail");
        const fl = det ? walk.first(det, "StyledFlickable") : null;
        const rows = walk.all(win.app, "AccountRow", []);
        const navY = nav ? Math.round(nav.mapToItem(win.app, 0, 0).y) : -1;
        rowYs[navY] = true;
        return [navY, rows.length, fl ? Math.round(fl.contentY) : -1, fl ? Math.round(fl.contentHeight) : -1].join(",");
    }
    FrameAnimation {
        running: true
        onTriggered: {
            if (!root.recording)
                return;
            root.frames.push(frameTime * 1000);
            const s = root.signature();
            if (s !== root.sig) {
                root.sig = s;
                root.lastMove = Date.now();
            }
        }
    }

    function later(ms, f): void {
        const t = Qt.createQmlObject("import QtQuick; Timer {}", root);
        t.interval = ms;
        t.triggered.connect(() => {
            t.destroy();
            f();
        });
        t.start();
    }

    function run(way: string, done: var): void {
        Music.fakeInfo = info(way === "unhide" ? "hidden" : "mixed", false, 1);
        later(400, () => {
            const det = walk.first(win.app, "MusicAccountDetail");
            const fl = walk.first(det, "StyledFlickable");
            fl.contentY = Math.min(160, Math.max(0, fl.contentHeight - fl.height));
            const before = {
                rows: walk.all(win.app, "AccountRow", []),
                y: fl.contentY,
                sections: walk.all(win.app, "MusicNavSection", []).filter(s => s.visible).length
            };
            later(300, () => {
                frames = [];
                rowYs = {};
                sig = signature();
                const t0 = Date.now();
                lastMove = t0;
                recording = true;
                const a0 = Date.now();
                if (way === "restart") {
                    Music.fakeInfo = info("hidden", true, 0);
                    Music.lists.epoch++;
                    Music.lists.hello();
                    later(300, () => {
                        const a1 = Date.now();
                        Music.fakeInfo = info("hidden", false, 1);
                        applyMs += Date.now() - a1;
                    });
                } else {
                    Music.fakeInfo = info(way === "unhide" ? "mixed" : "hidden", false, 2);
                }
                applyMs = Date.now() - a0;
                later(1500, () => {
                    recording = false;
                    const f = frames.slice().sort((a, b) => a - b);
                    const after = walk.all(win.app, "AccountRow", []);
                    const det2 = walk.first(win.app, "MusicAccountDetail");
                    const fl2 = det2 ? walk.first(det2, "StyledFlickable") : null;
                    console.log("ACCT " + JSON.stringify({
                        way: way,
                        apply_ms: applyMs,
                        frames: `over50 ${f.filter(x => x > 50).length}/${f.length} max ${(f[f.length - 1] ?? 0).toFixed(1)}`,
                        settle_ms: Math.max(0, lastMove - t0),
                        rows_rebuilt: !after.some(r => before.rows.includes(r)),
                        detail_scroll: `${Math.round(before.y)} -> ${fl2 ? Math.round(fl2.contentY) : "gone"}`,
                        accounts_row_places: Object.keys(rowYs).length,
                        sidebar_sections: `${before.sections} -> ${walk.all(win.app, "MusicNavSection", []).filter(s => s.visible).length}`
                    }));
                    done();
                });
            });
        });
    }

    Component.onCompleted: {
        ThemeFile.fake = {
            style: "filled",
            font: "rubik"
        };
        FakeMusic.use({
            abs: true,
            player: true,
            accounts: accounts("mixed", false),
            layout: {
                window: FakeMusic.layout({
                    nowPlaying: "bar+panel"
                })
            }
        });
        win.app.router.stack = [
            {
                view: "accounts"
            }
        ];
        later(800, () => {
            const page = walk.first(win.app, "MusicAccountsPage");
            page.selected = "books";
            later(300, () => run("restart", () => later(300, () => run("inplace", () => later(300, () => run("unhide", () => {
                                    console.log("ACCT DONE");
                                    Qt.quit();
                                }))))));
        });
    }

    FloatingWindow {
        implicitWidth: 1400
        implicitHeight: 640
        color: "transparent"

        MusicAppWin {
            id: win
            place: "window"
            height: 620
        }
    }
}
