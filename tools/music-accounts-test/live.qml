//@ pragma UseQApplication
import Quickshell
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/modules/music"
import "pages"

// The accounts manager through the real path: the real
// MusicApp talking to a real `spectra-music serve` (live.sh starts it on a
// temp socket with a local navidrome behind a slow proxy). It presses the
// real buttons (their `clicked()`): Test connection on the add form's
// server step and in an account's detail, then Sync all and Stop. Every
// `music_done` and each state change of `check` and the account's sync
// is printed (LIVE lines). Never against the user's service.
ShellRoot {
    id: root

    property real t0: Date.now()
    function log(what: string, o: var): void {
        console.log("LIVE " + (Date.now() - t0) + "ms " + what + " " + JSON.stringify(o ?? null));
    }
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
    function button(text: string): var {
        return all(win.app, "Button", []).find(b => b.text === text && b.visible) ?? null;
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
    // Calls f once ok() holds (checked every 50 ms), else logs a timeout.
    function when(what: string, ok: var, f: var, ms: int): void {
        const start = Date.now();
        const tick = () => {
            if (ok())
                return f(Date.now() - start);
            if (Date.now() - start > ms) {
                log("TIMEOUT " + what, null);
                return f(-1);
            }
            later(50, tick);
        };
        tick();
    }

    Connections {
        target: MusicLink
        function onMusicDone(msg) {
            root.log("music_done", msg);
        }
    }
    property string lastCheck: ""
    property string lastSync: ""
    Connections {
        target: Music
        function onInfoChanged() {
            const c = JSON.stringify(Music.info.check ?? null);
            if (c !== root.lastCheck) {
                root.lastCheck = c;
                root.log("state.check", Music.info.check ?? null);
            }
            const s = JSON.stringify((Music.info.accounts ?? []).map(a => [a.name, a.sync?.status, a.sync?.phase, a.sync?.done, a.sync?.total]));
            if (s !== root.lastSync) {
                root.lastSync = s;
                root.log("state.sync", {
                    accounts: JSON.parse(s),
                    library: Music.info.library?.status
                });
            }
        }
    }

    function stepAddTest(next: var): void {
        win.app.router.tab("accounts", {
            add: true
        });
        later(500, () => {
            const add = all(win.app, "MusicAccountAdd", [])[0];
            add.kind = "subsonic";
            add.step = 2;
            const fields = all(add, "Field", []);
            const byHint = p => fields.find(f => f.placeholder === p);
            byHint("https://music.example.net").text = Quickshell.env("LIVE_URL");
            byHint("music").text = "second";
            // User and password: the two fields without placeholders, in order.
            const plain = fields.filter(f => f.placeholder === "" && f.visible);
            plain[0].text = "admin";
            plain[1].text = "pw-live";
            later(200, () => {
                const b = button("Test connection");
                log("press Test connection (add form)", {
                    found: b !== null,
                    enabled: b?.enabled
                });
                b?.clicked();
                when("the add form's result", () => add.check?.step === "done", ms => {
                    const r = all(add, "AccountCheckResult", [])[0];
                    log("add form shows", {
                        after_ms: ms,
                        line: r?.line ?? null,
                        visible: r?.visible,
                        next_enabled: add.passed
                    });
                    next();
                }, 5000);
            });
        });
    }
    function stepDetailTest(next: var): void {
        win.app.router.tab("accounts", null);
        later(500, () => {
            const page = all(win.app, "MusicAccountsPage", [])[0];
            page.selected = "nd";
            page.again = "";
            later(300, () => {
                const b = button("Test connection");
                log("press Test connection (detail)", {
                    found: b !== null
                });
                b?.clicked();
                when("the detail's result", () => Music.info.check?.account === "nd" && Music.info.check?.step === "done", ms => {
                    const r = all(win.app, "AccountCheckResult", []).find(x => x.visible);
                    log("detail shows", {
                        after_ms: ms,
                        line: r?.line ?? null
                    });
                    next();
                }, 5000);
            });
        });
    }
    // Sync all syncs what changed (nothing here: done at once); a full
    // sync (`sync --full`) fetches every album, and Stop ends it.
    function stepStop(next: var): void {
        const sync = button("Sync all");
        log("press Sync all", {
            found: sync !== null
        });
        const was = Music.info.accounts?.[0]?.sync?.synced_at;
        sync?.clicked();
        when("synced", () => Music.info.accounts?.[0]?.sync?.synced_at !== was && !MusicAccounts.syncing, ms => {
            log("Sync all done", {
                after_ms: ms,
                sync: Music.info.accounts?.[0]?.sync
            });
            stepFullStop(next);
        }, 20000);
    }
    function stepFullStop(next: var): void {
        log("sync --full", null);
        Music.act("sync", {
            mode: "full"
        }, null);
        when("syncing", () => (Music.info.accounts ?? []).some(a => a.sync?.status === "syncing" && a.sync?.phase === "albums"), ms => {
            later(50, () => {
                const stop = button("Stop");
                log("press Stop", {
                    found: stop !== null,
                    sync: Music.info.accounts?.[0]?.sync
                });
                const t = Date.now();
                stop?.clicked();
                when("stopped", () => !MusicAccounts.syncing, ms2 => {
                    log("stopped", {
                        after_ms: ms2,
                        sync: Music.info.accounts?.[0]?.sync,
                        library: Music.info.library
                    });
                    // Still stopped a moment later (no late progress brings it back).
                    later(2500, () => {
                        log("2.5 s later", {
                            syncing: MusicAccounts.syncing,
                            sync: Music.info.accounts?.[0]?.sync,
                            header: button("Sync all") !== null ? "Sync all" : button("Stop") !== null ? "Stop" : "none"
                        });
                        next();
                    });
                }, 5000);
            });
        }, 20000);
    }

    Component.onCompleted: {
        ThemeFile.fake = {
            style: "filled",
            font: "rubik"
        };
        when("connected", () => MusicLink.connected && (Music.info.accounts ?? []).some(a => a.status === "ok") && !MusicAccounts.syncing, () => {
            log("connected", {
                accounts: (Music.info.accounts ?? []).map(a => a.name)
            });
            stepAddTest(() => stepDetailTest(() => stepStop(() => {
                        console.log("LIVE DONE");
                        Qt.quit();
                    })));
        }, 60000);
    }

    FloatingWindow {
        implicitWidth: 1400
        implicitHeight: 900
        color: "transparent"

        MusicAppWin {
            id: win
            place: "window"
        }
    }
}
