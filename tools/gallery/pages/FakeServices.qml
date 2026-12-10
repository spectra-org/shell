pragma Singleton

import Quickshell
import QtQuick
import "../shell/core"

// What the apps' services would answer for the fake daemon state: the
// gallery runs no service, so their sharing rules are applied here, once,
// from Daemon.state.modes (with each app's default [modes] sharing). A page
// sets the mode (galleryState, shell.qml) and every module shows what a real
// share shows; no page hides anything itself. Gallery only.
Singleton {
    id: root

    readonly property var modes: Daemon.state?.modes ?? []
    readonly property bool sharing: modes.indexOf("sharing") >= 0

    // calendar-core Config::privacy: [calendar.modes] sharing busy | hidden | shown.
    readonly property string calendarPrivate: {
        const s = Fake.calendarInfo.sharing;
        return sharing && (s === "busy" || s === "hidden") ? s : "none";
    }
    // music-core: [music.modes] sharing = "hidden" (the default).
    readonly property bool musicHidden: sharing
    // vault-core: [modes] sharing = "hidden" (the default).
    readonly property bool vaultPrivate: sharing

    // The accounts as the page's state has them (`calendar.accounts`; none: a
    // fresh install).
    function calendarInfo(): var {
        return Object.assign({}, Fake.calendarInfo, {
            accounts: Daemon.state?.calendar?.accounts ?? Fake.calendarInfo.accounts,
            private: root.calendarPrivate
        });
    }

    // calendar-service view::apply: busy keeps the times only, hidden nothing.
    function calendarReply(): var {
        const p = root.calendarPrivate;
        const events = p === "hidden" ? [] : p === "busy" ? Fake.calendarEvents.map(e => Object.assign({}, e, {
                account: "",
                calendar: "",
                title: "",
                location: "",
                notes: "",
                color: "",
                editable: false
            })) : Fake.calendarEvents;
        return {
            from: "2026-10-26",
            to: "2026-12-07",
            hidden: p === "hidden",
            events: events
        };
    }

    // A pkexec request's message (the Polkit pages).
    readonly property string polkitMessage: "Authentication is needed to run `/run/current-system/sw/bin/demo-recorder' as the super user"

    // Every fake text a share must never show (shell.qml fails a sharing
    // render that draws one): event titles and places, notification texts,
    // track, album and artist names, lyrics, usernames and hosts.
    readonly property var privateTexts: {
        const out = new Set();
        const add = s => {
            if (typeof s === "string" && s.length >= 4)
                out.add(s);
        };
        for (const e of Fake.calendarEvents) {
            add(e.title);
            add(e.location);
        }
        for (const n of Fake.notifications) {
            add(n.summary);
            add(n.body);
        }
        for (const t of FakeMusic.glassTracks)
            add(t.title);
        for (const a of FakeMusic.albums) {
            add(a.name);
            add(a.artist);
        }
        for (const l of FakeMusic.lyricLines)
            add(l);
        add(root.polkitMessage);
        for (const s of ["alice.dev", "alice-dev", "alice@example.org", "alice@contoso.com", "alice@proton.me", "alicegames", "github.com", "2208 4471"])
            add(s);
        return Array.from(out);
    }

    // The private texts drawn under `item` (visible Text-like items).
    function leaks(item: Item): var {
        const found = [];
        const walk = it => {
            if (!it || !it.visible || it.opacity === 0)
                return;
            const t = it.text;
            if (typeof t === "string" && t !== "")
                for (const p of root.privateTexts)
                    if (t.indexOf(p) >= 0)
                        found.push(p);
            for (const c of it.children ?? [])
                walk(c);
        };
        walk(item);
        return Array.from(new Set(found));
    }
}
