//@ pragma UseQApplication
import Quickshell
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/modules/music"
import "pages"

// A fresh install, all in the UI: the real MusicApp against a
// real `spectra-music serve` with no config and an empty state dir
// (onboard.sh). It checks the app opens on Add account, fills the
// steps (Subsonic, server, user, password), presses Test connection, then
// Add, and waits for the library to fill. ONBOARD lines.
ShellRoot {
    id: root

    property real t0: Date.now()
    function log(what: string, o: var): void {
        console.log("ONBOARD " + (Date.now() - t0) + "ms " + what + " " + JSON.stringify(o ?? null));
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
    function shown(item: var): bool {
        for (let i = item; i; i = i.parent)
            if (!i.visible)
                return false;
        return true;
    }
    function button(text: string): var {
        return all(win.app, "Button", []).find(b => b.text === text && shown(b)) ?? null;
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

    function fill(add: var): void {
        // Step 1: the kind tile, then Next.
        add.kind = "subsonic";
        button("Next")?.clicked();
        later(300, () => {
            log("step", {
                step: add.step
            });
            const fields = all(add, "Field", []).filter(f => shown(f));
            const byHint = p => fields.find(f => f.placeholder === p);
            byHint("https://music.example.net").text = Quickshell.env("ONBOARD_URL");
            byHint("music").text = "nd";
            const plain = fields.filter(f => f.placeholder === "");
            plain[0].text = "admin";
            plain[1].text = "pw-onboard";
            later(200, () => {
                const t = button("Test connection");
                log("press Test connection", {
                    found: t !== null
                });
                t?.clicked();
                when("test passed", () => add.passed, ms => {
                    log("tested", {
                        after_ms: ms,
                        check: Music.info.check ?? null
                    });
                    const a = button("Add");
                    log("press Add", {
                        found: a !== null,
                        enabled: a?.enabled
                    });
                    a?.clicked();
                    when("library filled", () => (Music.info.library?.albums ?? 0) > 0 && (Music.info.accounts ?? []).some(x => x.name === "nd" && x.status === "ok"), ms2 => {
                        const host = all(win.app, "MusicPageHost", [])[0];
                        log("content", {
                            after_ms: ms2,
                            status: Music.status,
                            albums: Music.info.library?.albums,
                            accounts: (Music.info.accounts ?? []).map(x => [x.name, x.source, x.login, x.status]),
                            setup: win.app.setup,
                            ok: win.app.ok,
                            page_host: host ? shown(host) : null
                        });
                        console.log("ONBOARD DONE");
                        Qt.quit();
                    }, 60000);
                }, 15000);
            });
        });
    }

    Component.onCompleted: {
        ThemeFile.fake = {
            style: "filled",
            font: "rubik"
        };
        when("no account", () => MusicLink.connected && Music.status === "no_account", ms => {
            log("service says", {
                after_ms: ms,
                status: Music.status,
                enable: Music.info.enable
            });
            later(500, () => {
                const host = all(win.app, "MusicPageHost", [])[0];
                const add = all(win.app, "MusicAccountAdd", []).find(x => shown(x));
                const page = all(win.app, "MusicAccountsPage", []).find(x => shown(x));
                const status = all(win.app, "MusicStatus", []).filter(x => shown(x)).map(x => x.status);
                log("opens on", {
                    setup: win.app.setup,
                    accounts_page: page !== undefined,
                    add_steps: add !== undefined,
                    status_cards: status,
                    title: add ? all(add, "Label", []).map(l => l.text).find(t => t === "Add an account") : null
                });
                if (!add) {
                    console.log("ONBOARD FAIL");
                    Qt.quit();
                    return;
                }
                fill(add);
            });
        }, 30000);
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
