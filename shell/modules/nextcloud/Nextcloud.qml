pragma Singleton

import Quickshell
import QtQuick
import "../../core"

// The Nextcloud folder sync (174) for the bar entry: the module's own
// connection to `spectra-nextcloud` (ServiceLink; folder names, the account
// and the server never pass the daemon), what the entry shows, and the
// popout's actions. The daemon keeps the service running; this never
// starts it, and never opens a browser or a window by itself: only the
// user's press does. Data only.
//   info:      the service's last `state` (null while none answers)
//   kind:      what the entry shows: "" (nothing: no service, no account),
//              "idle", "syncing" (a run longer than syncDelayMs), "conflict",
//              "error", "paused", "signin"
//   conflicts: conflict copies over every folder
//   hideNames: privacy.nextcloud (the sharing preset holds it during a share)
//   syncNow(), pauseAll(), resumeAll(), signIn(), openInBrowser(),
//   openConflict(folder)
Singleton {
    id: root

    property var info: null
    readonly property bool connected: link.connected
    // How long a run goes before the entry shows it (no flicker on small
    // runs); the gallery sets 0.
    property int syncDelayMs: 2000

    readonly property var account: info?.account ?? null
    readonly property var folders: info?.folders ?? []
    readonly property string raw: info?.state ?? "idle"
    readonly property bool signedIn: account?.login === "ok"
    readonly property int conflicts: folders.reduce((n, f) => n + (f.conflicts ?? []).length, 0)
    readonly property bool allPaused: folders.length > 0 && folders.every(f => f.paused)
    readonly property bool hideNames: Daemon.setting("privacy.nextcloud", Daemon.state?.share_hold === true || (Daemon.state?.modes ?? []).includes("sharing")) === true

    property bool _longRun: false
    Timer {
        running: root.raw === "syncing" && !root._longRun
        interval: Math.max(1, root.syncDelayMs)
        onTriggered: root._longRun = true
    }
    onRawChanged: {
        if (raw !== "syncing")
            _longRun = false;
        else if (syncDelayMs <= 0)
            _longRun = true;
    }

    readonly property string kind: {
        // No account at all: the app is not in use; nothing shows (173).
        if (info === null || account === null)
            return "";
        if (!signedIn || raw === "signin")
            return "signin";
        if (raw === "error" || raw === "conflict" || raw === "paused")
            return raw;
        if (raw === "syncing" && (_longRun || syncDelayMs <= 0))
            return "syncing";
        return "idle";
    }

    // The newest good run of any folder (Unix seconds, 0: none yet).
    readonly property real lastSync: folders.reduce((m, f) => Math.max(m, f.last_sync ?? 0), 0)

    property int _seq: 0
    function send(type: string, extra: var): void {
        _seq++;
        link.send(Object.assign({
            type: type,
            seq: _seq
        }, extra ?? {}));
    }
    function syncNow(): void {
        send("sync_now");
    }
    function pauseAll(): void {
        send("pause");
    }
    function resumeAll(): void {
        send("resume");
    }
    // The app's window, where the sign-in starts on the user's press; the
    // daemon opens it (the welcome's step asks the same way).
    function signIn(): void {
        Daemon.send({
            type: "nextcloud",
            op: "sign_in"
        });
    }
    function open(target: string): void {
        if (target === "")
            return;
        Quickshell.execDetached({
            command: ["xdg-open", target],
            workingDirectory: Quickshell.env("HOME"),
            environment: SessionEnv.restore
        });
    }
    function openInBrowser(): void {
        open(account?.url ?? "");
    }
    // The folder holding the folder's first conflict copy, in the file
    // manager (Files' conflict view, NC, takes it from there).
    function openConflict(folder: var): void {
        const c = (folder?.conflicts ?? [])[0];
        if (!folder || c === undefined)
            return;
        const cut = c.lastIndexOf("/");
        open(folder.id + (cut > 0 ? "/" + c.substring(0, cut) : ""));
    }

    ServiceLink {
        id: link
        app: "nextcloud"
        onLost: root.info = null
        onMessage: msg => {
            if (msg.type === "state")
                root.info = msg.state ?? null;
            else if (msg.type === "bye")
                root.info = null;
            else if (msg.type === "done" && (msg.error ?? "") !== "")
                console.warn("nextcloud: " + msg.error);
        }
    }
}
