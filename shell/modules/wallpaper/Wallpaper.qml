pragma Singleton

import Quickshell
import QtQuick
import "../../core"
import "../launcher/fzf.js" as Fzf

// Wallpaper per screen and the picker's preview and target (the picker
// is the launcher's wallpaper mode, LauncherWallpapers). Data only, no
// visuals.
Singleton {
    id: root

    // The target: every monitor, or only `screenName`.
    property string screenName: ""
    property bool allMonitors: true

    // Image shown instead of the daemon's while the picker browses; null = none.
    // It covers every screen when `allMonitors`, else only `screenName`.
    property var previewPath: null
    // A whole wallpaper set previewed (WallpaperSets): {name, placed:
    // {screen: path}}; it covers the screens it places a picture on.
    property var previewSet: null

    // `present`: the daemon has an entry for this screen. Without one no
    // background layer is drawn.
    readonly property var fallback: ({
            path: null,
            fit: "cover",
            present: false
        })

    // privacy.wallpaper (127; the sharing preset: a share hold or the sharing mode).
    // A bool only notifies on change, so the list below is not rebuilt on
    // every state push (which would reset the picker's selection).
    readonly property bool hold: Daemon.setting("privacy.wallpaper", Daemon.state?.share_hold === true || (Daemon.state?.modes ?? []).includes("sharing")) === true

    // The last `wallpapers` push (the picker's pictures, sorted by `rel`).
    readonly property var listDefault: ({
            dir: "",
            items: [],
            modes: ({}),
            private: [],
            private_config: [],
            choices: false,
            sets: [],
            set: null
        })
    property var list: listDefault

    // Private items are filtered live, so a share starting while the picker is
    // open removes them at once.
    readonly property var items: {
        const all = root.list.items;
        return hold ? all.filter(i => !i.private) : all;
    }

    // {path: thumbnail} from the daemon's cache: the file, or
    // "" while it is being made. A picture without one (no cache, or it
    // failed) is not in it: the strip decodes the picture itself.
    readonly property var thumbs: {
        const m = {};
        for (const i of root.list.items) {
            if (typeof i.thumb === "string")
                m[i.path] = i.thumb;
        }
        return m;
    }

    readonly property var finder: new Fzf.Finder(items, {
        selector: i => i.rel ?? ""
    })

    function rank(q) {
        if (q.trim() === "")
            return items;
        return finder.find(q.trim()).sort((a, b) => b.score - a.score || (a.item.rel ?? "").localeCompare(b.item.rel ?? "")).map(r => r.item);
    }

    // No live preview during a share hold: it would replace the safe image on
    // a shared monitor. Enter still applies.
    onHoldChanged: {
        if (hold) {
            previewPath = null;
            previewSet = null;
        }
    }

    // {name: {path, fit, present}}. Every `state` message is a fresh
    // JSON.parse, so an entry is replaced only when its content changes
    // (BarConfig pattern).
    property var current: ({})

    function resolve() {
        const map = Daemon.state?.wallpaper ?? {};
        const names = new Set(Object.keys(map));
        for (const s of Quickshell.screens)
            names.add(s.name);
        const next = {};
        let changed = false;
        for (const name of names) {
            const daemon = map[name] ?? fallback;
            const present = map[name] !== undefined;
            const inSet = previewSet?.placed?.[name];
            const previewing = typeof inSet === "string" || (previewPath !== null && (allMonitors || name === screenName));
            const want = previewing ? {
                path: typeof inSet === "string" ? inSet : previewPath,
                fit: daemon.fit ?? "cover",
                present: present
            } : {
                path: daemon.path ?? null,
                fit: daemon.fit ?? "cover",
                present: present
            };
            const old = current[name];
            if (old !== undefined && old.path === want.path && old.fit === want.fit && old.present === want.present) {
                next[name] = old;
            } else {
                next[name] = want;
                changed = true;
                Theme.log("wallpaper picked on " + name + ": " + (want.path ?? ""));
            }
        }
        if (changed || Object.keys(next).length !== Object.keys(current).length)
            current = next;
    }

    Component.onCompleted: resolve()
    onPreviewPathChanged: {
        resolve();
        tellPreview();
    }
    onPreviewSetChanged: {
        resolve();
        Daemon.send({
            type: "wallpaper_preview_set",
            name: previewSet?.name ?? null,
            paths: previewSet?.placed ?? {}
        });
    }
    onAllMonitorsChanged: {
        resolve();
        if (previewPath !== null)
            tellPreview();
    }
    onScreenNameChanged: resolve()

    // The daemon's theme may follow the preview (`[theme]
    // follow_preview`); null ends it. Sent only when the preview changes,
    // which the strip already holds back until the selection rests.
    function tellPreview() {
        Daemon.send({
            type: "wallpaper_preview",
            path: previewPath,
            monitor: allMonitors ? null : screenName
        });
    }

    Connections {
        target: Daemon

        function onMessage(msg) {
            if (msg.type === "wallpapers")
                root.list = {
                    dir: msg.dir ?? "",
                    items: msg.items ?? [],
                    modes: msg.modes ?? {},
                    private: msg.private ?? [],
                    private_config: msg.private_config ?? [],
                    choices: msg.choices === true,
                    sets: msg.sets ?? [],
                    set: msg.set ?? null
                };
        }
        function onReset() {
            root.list = root.listDefault;
        }
        function onStateChanged() {
            root.resolve();
            root.settle();
        }
    }

    Connections {
        target: Quickshell

        function onScreensChanged() {
            root.resolve();
        }
    }

    // A file:// URL whose name may contain #, ? or %.
    function fileUrl(path) {
        return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : "";
    }

    // Same object as long as this screen's wallpaper is unchanged.
    function forScreen(name) {
        return current[name] ?? fallback;
    }

    // Back to what the daemon shows: no preview, nothing waiting.
    function reset(): void {
        applying = false;
        previewPath = null;
        previewSet = null;
    }

    function preview(path) {
        if (hold)
            return;
        previewPath = path || null;
    }

    // After apply the preview stays up until the daemon's state shows the
    // pick (or the timer gives up), so the old image doesn't flash back.
    property bool applying: false

    function settle() {
        if (!applying)
            return;
        const map = Daemon.state?.wallpaper ?? {};
        if (previewSet !== null) {
            const placed = previewSet.placed ?? {};
            if (Object.keys(placed).every(n => map[n]?.path === placed[n]))
                reset();
            return;
        }
        const shown = allMonitors ? Object.keys(map) : [screenName];
        if (shown.every(n => map[n]?.path === previewPath))
            reset();
    }

    // Remembered choices (120): the sharing wallpaper and the private
    // folders (the config's can't be unset here).
    // Shown only with `[wallpaper] picker_choices`; off, the lists below
    // are the config's alone.
    readonly property bool choicesOn: root.list.choices === true
    readonly property string sharingPath: root.list.modes?.sharing ?? ""
    readonly property var privateFolders: root.list.private ?? []
    readonly property var privateConfig: root.list.private_config ?? []

    // A picture's folder ("" at the top of the wallpaper dir).
    function folderOf(rel: string): string {
        const i = (rel ?? "").lastIndexOf("/");
        return i > 0 ? rel.slice(0, i) : "";
    }

    // The private folder covering `rel`, "" if none.
    function privateEntry(rel: string): string {
        for (const p of privateFolders) {
            if ((rel ?? "").startsWith(p + "/"))
                return p;
        }
        return "";
    }

    function setSharing(path: string, on: bool): void {
        Daemon.send({
            type: "wallpaper_mode",
            mode: "sharing",
            path: on ? path : null
        });
    }

    function setPrivate(folder: string, on: bool): void {
        Daemon.send({
            type: "wallpaper_private",
            folder: folder,
            on: on
        });
    }

    function apply(path) {
        if (!path)
            return;
        Daemon.send({
            type: "wallpaper",
            path: path,
            monitor: allMonitors ? null : screenName
        });
        // During a share hold nothing is previewed, not even the pick.
        if (hold) {
            reset();
            return;
        }
        previewPath = path;
        closeApplied();
    }

    // After a pick the preview is kept until the daemon shows it
    // (`settle`).
    function closeApplied(): void {
        applying = true;
        settleTimer.restart();
    }

    Timer {
        id: settleTimer
        interval: 1000
        onTriggered: {
            if (root.applying)
                root.reset();
        }
    }
}
