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
        const s = FakeCalendar.calendarInfo.sharing;
        return sharing && (s === "busy" || s === "hidden") ? s : "none";
    }
    // music-core: [music.modes] sharing = "hidden" (the default).
    readonly property bool musicHidden: sharing
    // vault-core: [modes] sharing = "hidden" (the default).
    readonly property bool vaultPrivate: sharing

    // The accounts as the page's state has them (`calendar.accounts`; none: a
    // fresh install).
    function calendarInfo(): var {
        return Object.assign({}, FakeCalendar.calendarInfo, {
            accounts: Daemon.state?.calendar?.accounts ?? FakeCalendar.calendarInfo.accounts,
            private: root.calendarPrivate
        });
    }

    // calendar-service view::apply: busy keeps the times only, hidden nothing.
    function calendarReply(): var {
        const p = root.calendarPrivate;
        const events = p === "hidden" ? [] : p === "busy" ? FakeCalendar.calendarEvents.map(e => Object.assign({}, e, {
                account: "",
                calendar: "",
                title: "",
                location: "",
                notes: "",
                color: "",
                editable: false
            })) : FakeCalendar.calendarEvents;
        return {
            from: "2026-10-26",
            to: "2026-12-07",
            hidden: p === "hidden",
            events: events
        };
    }

    // A pkexec request's message (the Polkit pages).
    readonly property string polkitMessage: "Authentication is needed to run `/run/current-system/sw/bin/demo-recorder' as the super user"

    // The nextcloud service (174) for the daemon's state.nextcloud: a page
    // sets the summary (nextcloudPart), the service answers with folders to
    // match. Folder names, the user and the server are private.
    readonly property var nextcloudFolderNames: ["Thesis", "Band demos", "Holiday photos", "Tax papers"]
    function nextcloudPart(kind: string): var {
        return {
            connected: true,
            sync: true,
            state: kind === "none" ? "signin" : kind,
            account: kind !== "none",
            signed_in: kind !== "none" && kind !== "signin",
            signing_in: false,
            folders: 4,
            paused: kind === "paused" ? 4 : 1,
            conflicts: kind === "conflict" ? 2 : 0,
            errors: kind === "error" ? 1 : 0
        };
    }
    // A failed folder as the service sends it (`error_kind` on the page's
    // part picks the kind): one file the server can't deliver (with
    // conflicts), or the desktop client holding the journal.
    function nextcloudError(kind: string): var {
        if (kind === "other_client")
            return {
                error: kind,
                reason: "Another sync client is using this folder. Quit the Nextcloud desktop client, then Try again",
                failures: 3
            };
        return {
            error: kind,
            reason: "The server can't deliver one file: Pertam-12345d60133.vx2 (it may be missing on the server)",
            file: "games/Saves/Pertam-12345d60133.vx2",
            failures: 1,
            conflicts: ["newconf (conflicted copy 2026-12-11 080210).cfg", "keys (conflicted copy 2026-12-11 080210).txt"]
        };
    }
    function nextcloudInfo(): var {
        const part = Daemon.state?.nextcloud ?? null;
        if (part === null)
            return null;
        const kind = part.state ?? "idle";
        const now = Math.floor(Date.now() / 1000);
        const n = root.nextcloudFolderNames;
        const folder = (i, local, remote, state, extra) => Object.assign({
                id: "/home/alice/" + local,
                name: n[i],
                local: "~/" + local,
                remote: "/" + remote,
                source: "config",
                state: state,
                paused: false,
                last_sync: now - 120,
                pending: 0,
                remote_changed: false,
                conflicts: [],
                errors: []
            }, extra ?? {});
        const pick = (want, other) => kind === want ? want : other;
        const folders = kind === "signin" ? [] : [folder(0, "Thesis", "Thesis", pick("error", "idle"), kind === "error" ? root.nextcloudError(part.error_kind ?? "server_file_broken") : {}), folder(1, "Music/demos", "Band", pick("syncing", "idle"), kind === "syncing" ? Object.assign({
                progress: {
                    files_done: 12,
                    files_total: 40
                }
            }, part.held ? {
                warning: {
                    kind: "other_client",
                    reason: "Another sync client is using this folder. Quit the Nextcloud desktop client"
                }
            } : {}) : {}), folder(2, "Pictures", "Photos", pick("conflict", "idle"), kind === "conflict" ? {
                conflicts: ["IMG_2041 (conflicted copy 2026-12-10 101512).jpg", "trip/IMG_2042 (conflicted copy 2026-12-10 101512).jpg"]
            } : {}), folder(3, "Documents/tax", "Tax", "paused", {
                paused: true
            })];
        if (kind === "paused")
            for (const f of folders)
                f.paused = true, f.state = "paused";
        return {
            state: kind,
            enabled: true,
            account: part.account ? {
                name: "nextcloud",
                kind: "nextcloud",
                url: "https://cloud.example.org",
                host: "cloud.example.org",
                login: part.signed_in ? "ok" : "expired",
                status: "ok",
                user: "alice",
                used_by: ["calendar"],
                shared: true
            } : null,
            folders: folders
        };
    }

    // Every fake text a share must never show (shell.qml fails a sharing
    // render that draws one): event titles and places, notification texts,
    // track, album and artist names, lyrics, usernames and hosts, Wi-Fi
    // networks and Bluetooth devices.
    readonly property var privateTexts: {
        const out = new Set();
        const add = s => {
            if (typeof s === "string" && s.length >= 4)
                out.add(s);
        };
        for (const e of FakeCalendar.calendarEvents) {
            add(e.title);
            add(e.location);
        }
        for (const n of FakeNotifications.notifications) {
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
        for (const s of FakeAccounts.privateTexts)
            add(s);
        for (const r of FakeRadios.privateTexts)
            add(r);
        for (const p of FakePlugins.privateTexts)
            add(p);
        for (const f of root.nextcloudFolderNames)
            add(f);
        add("cloud.example.org");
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
