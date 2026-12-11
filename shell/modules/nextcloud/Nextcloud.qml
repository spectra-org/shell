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
//   kind:      what the entry shows: "" (nothing: no service, no account
//              unless [apps.nextcloud] no_account = "connect"),
//              "idle", "syncing" (a run longer than syncDelayMs), "conflict",
//              "error", "paused", "signin"
//   conflicts: conflict copies over every folder
//   hideNames: privacy.nextcloud (the sharing preset holds it during a share)
//   syncNow(), syncFolder(id), pauseAll(), resumeAll(), signIn(), openInBrowser(),
//   manageFolders(), openConflict(folder)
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
        // No account at all: nothing shows (173), or the sign-in with
        // `[apps.nextcloud] no_account = "connect"`.
        if (info === null)
            return "";
        if (account === null)
            return Daemon.state?.apps?.nextcloud?.no_account === "connect" ? "signin" : "";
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
    // One folder now (a failed row's Try again).
    function syncFolder(id: string): void {
        send("sync_now", id !== "" ? {
            folder: id
        } : {});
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
    function openInBrowser(): void {
        AppScope.openUrl(account?.url ?? "");
    }
    // The app's window on its Folders page.
    function manageFolders(): void {
        Quickshell.execDetached({
            command: AppScope.command("spectra-nextcloud", ["spectra-nextcloud", "app", "open", "--page", "folders"]),
            workingDirectory: Quickshell.env("HOME"),
            environment: SessionEnv.restore
        });
    }
    // The folder's first conflict copy in Files: `spectra-files open` on a
    // conflict copy opens Files' conflict view (NC) on it.
    function openConflict(folder: var): void {
        const c = (folder?.conflicts ?? [])[0];
        if (!folder || c === undefined)
            return;
        Quickshell.execDetached({
            command: AppScope.command("spectra-files", ["spectra-files", "open", folder.id + "/" + c]),
            workingDirectory: Quickshell.env("HOME"),
            environment: SessionEnv.restore
        });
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
