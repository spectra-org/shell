pragma Singleton

import Quickshell
import QtQuick
import "../../../core"

// The Nextcloud entry's glyphs, colours and words (174 NB1), one place
// for the entry, the popout and its rows.
Singleton {
    // The entry's glyph per kind (Nextcloud.kind).
    function glyph(kind: string): string {
        return ({
                syncing: "cloud_sync",
                conflict: "cloud",
                error: "cloud_off",
                signin: "key",
                paused: "cloud",
                idle: "cloud_done"
            })[kind] ?? "cloud";
    }
    // The colour of a kind or a folder's state.
    function tone(state: string): color {
        if (state === "syncing")
            return Theme.primary;
        if (state === "conflict")
            return Theme.yellow;
        if (state === "error" || state === "signin")
            return Theme.error;
        if (state === "paused")
            return Theme.outline;
        if (state === "idle")
            return Theme.green;
        return Theme.onSurfaceVariant;
    }
    // A folder's trailing glyph ("" for a conflict: the row says "Open").
    function folderGlyph(state: string): string {
        return ({
                idle: "check",
                syncing: "sync",
                pending: "schedule",
                paused: "pause",
                error: "close",
                signin: "key"
            })[state] ?? "";
    }
    // A folder's `error` kind in words, when the service sent no `reason`
    // (an older one).
    function error(kind: string): string {
        return ({
                offline: "Can't reach the server; trying again by itself",
                signin: "The server refused the sign-in: sign in again",
                no_space: "Your Nextcloud storage is full",
                disk_full: "This computer's disk is full",
                other_client: "Another sync client is using this folder. Quit the Nextcloud desktop client, then Try again",
                server_file_broken: "The server can't deliver one file (it may be missing on the server)",
                local_access: "Can't write to the local folder (permission denied)",
                local_missing: "The local folder is missing",
                server: "The server had an error; it may be busy or updating",
                tls: "The server's certificate isn't trusted",
                no_client: "nextcloudcmd is missing"
            })[kind] ?? "The sync failed";
    }
    // "now", "2 min ago", "3 h ago", "2 days ago" (Unix seconds).
    function ago(t: real, now: real): string {
        if (!t)
            return "";
        const s = Math.max(0, now - t);
        if (s < 60)
            return "now";
        if (s < 3600)
            return Math.floor(s / 60) + " min ago";
        if (s < 86400)
            return Math.floor(s / 3600) + " h ago";
        const d = Math.floor(s / 86400);
        return d === 1 ? "yesterday" : d + " days ago";
    }
    function plural(n: int, one: string, many: string): string {
        return n + " " + (n === 1 ? one : many);
    }
}
