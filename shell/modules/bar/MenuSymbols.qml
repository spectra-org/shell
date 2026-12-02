pragma Singleton

import Quickshell
import QtQuick

// Material Symbols glyph for a menu entry: first its icon name, then
// English keywords in its label. Data only, no visuals; reusable by any
// menu. "" when nothing matches (the caller then shows the app's icon).
//   glyphFor(icon, label): icon is the entry's icon URL as Quickshell gives
//     it: `image://icon/<name>[?path=…]` for a DBusMenu icon-name,
//     `image://qsimage/<id>/<n>` for icon-data (a pixmap: no name, so only
//     the label can match)
//   iconName(icon): the theme name in such a URL, "" when it has none
Singleton {
    id: root

    // Freedesktop icon names (and a few common app ones). Matched after
    // dropping a "-symbolic" suffix.
    readonly property var names: ({
            "application-exit": "logout",
            "system-log-out": "logout",
            "system-shutdown": "power_settings_new",
            "system-reboot": "restart_alt",
            "system-lock-screen": "lock",
            "document-open": "folder_open",
            "document-open-folder": "folder_open",
            "folder": "folder",
            "folder-open": "folder_open",
            "document-new": "add",
            "document-save": "save",
            "list-add": "add",
            "list-remove": "remove",
            "edit-copy": "content_copy",
            "edit-paste": "content_paste",
            "edit-delete": "delete",
            "edit-find": "search",
            "system-search": "search",
            "configure": "settings",
            "settings": "settings",
            "preferences-system": "settings",
            "preferences-other": "settings",
            "preferences-desktop": "settings",
            "emblem-system": "settings",
            "gtk-preferences": "settings",
            "help-about": "info",
            "dialog-information": "info",
            "help-contents": "help",
            "help-browser": "help",
            "help-faq": "help",
            "dialog-warning": "warning",
            "dialog-error": "error",
            "view-refresh": "refresh",
            "emblem-synchronizing": "sync",
            "view-visible": "visibility",
            "view-hidden": "visibility_off",
            "window-close": "close",
            "window-new": "open_in_new",
            "internet-web-browser": "public",
            "applications-internet": "public",
            "media-playback-start": "play_arrow",
            "media-playback-pause": "pause",
            "media-playback-stop": "stop",
            "media-skip-forward": "skip_next",
            "media-skip-backward": "skip_previous",
            "audio-volume-muted": "volume_off",
            "audio-volume-high": "volume_up",
            "user-identity": "account_circle",
            "avatar-default": "account_circle",
            "mail-message-new": "mail",
            "notifications": "notifications"
        })

    // Label keywords, first match wins (so "open folder" comes before
    // "open"). Whole words, case-insensitive.
    readonly property var keywords: [
        {
            re: /\b(quit|exit)\b/i,
            glyph: "logout"
        },
        {
            re: /\blog ?out\b|\bsign ?out\b/i,
            glyph: "logout"
        },
        {
            re: /\blog ?in\b|\bsign ?in\b/i,
            glyph: "login"
        },
        {
            re: /\b(settings|preferences|configure|options)\b/i,
            glyph: "settings"
        },
        {
            re: /\babout\b/i,
            glyph: "info"
        },
        {
            re: /\bhelp\b/i,
            glyph: "help"
        },
        {
            re: /\bopen\b.*\bfolder\b|\bfolder\b/i,
            glyph: "folder_open"
        },
        {
            re: /\bbrowser\b|\bwebsite\b/i,
            glyph: "public"
        },
        {
            re: /\bpause\b/i,
            glyph: "pause"
        },
        {
            re: /\b(resume|play)\b/i,
            glyph: "play_arrow"
        },
        {
            re: /\bsync\b/i,
            glyph: "sync"
        },
        {
            re: /\bunmute\b/i,
            glyph: "volume_up"
        },
        {
            re: /\bmute\b/i,
            glyph: "volume_off"
        },
        {
            re: /\bhide\b/i,
            glyph: "visibility_off"
        },
        {
            re: /\bshow\b/i,
            glyph: "visibility"
        },
        {
            re: /\b(restart|reload|refresh)\b/i,
            glyph: "refresh"
        },
        {
            re: /\baccounts?\b/i,
            glyph: "account_circle"
        },
        {
            re: /\bnotifications?\b/i,
            glyph: "notifications"
        },
        {
            re: /\bopen\b/i,
            glyph: "open_in_new"
        }
    ]

    function iconName(icon: string): string {
        const m = /^image:\/\/icon\/([^?]*)/.exec(icon ?? "");
        if (!m)
            return "";
        // Some apps send a file path as the name: use its base name.
        const base = m[1].split("/").pop();
        return base.replace(/\.(png|svg|xpm)$/i, "");
    }

    function glyphFor(icon: string, label: string): string {
        const name = iconName(icon).replace(/-symbolic$/, "");
        if (name !== "" && names[name] !== undefined)
            return names[name];
        for (const k of keywords) {
            if (k.re.test(label ?? ""))
                return k.glyph;
        }
        return "";
    }
}
