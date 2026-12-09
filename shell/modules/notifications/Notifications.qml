pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"

// Notification popups and the history panel state. Data only, no visuals.
Singleton {
    id: root

    readonly property var popups: Daemon.state?.popups ?? []
    // The last `history` reply.
    property var history: []
    property bool serving: false

    Connections {
        target: Daemon
        function onMessage(msg) {
            if (msg.type !== "history")
                return;
            root.history = msg.items ?? [];
            root.serving = msg.serving === true;
        }
        function onReset() {
            root.history = [];
            root.serving = false;
        }
    }
    property bool panelOpen: false
    // Monitor name the panel opened on (the focused one at that time).
    property string panelScreen: ""

    // History look ("stacks" default, "caelestia", "cards", "timeline",
    // "filters"), place, do not disturb (state.notifications).
    readonly property string look: {
        const l = Daemon.state?.notifications?.history?.look;
        return ["caelestia", "cards", "timeline", "filters"].includes(l) ? l : "stacks";
    }
    readonly property string place: Daemon.state?.notifications?.history?.place === "float" ? "float" : "drawer"
    // History cards show their actions and × always (166 NA1), or on hover.
    readonly property bool actionsAlways: Daemon.state?.notifications?.history?.actions !== "hover"
    readonly property bool dnd: Daemon.state?.notifications?.dnd === true

    // The split lists, kept as a string so a state push that does not
    // change them does not rebuild the history rows.
    readonly property string _splitJson: JSON.stringify([Daemon.state?.notifications?.history?.split_by_image ?? [], Daemon.state?.notifications?.history?.no_split ?? []])
    readonly property var _split: JSON.parse(_splitJson)

    // The desktop entry of a notification's app (its desktop-entry hint,
    // else its app name), or null.
    function appEntry(n): var {
        void DesktopEntries.applications.values;
        const id = n.desktop_entry || n.app || "";
        if (id === "")
            return null;
        // Apps often send a shorter id than their desktop file's (Zen sends
        // "zen" for zen-beta.desktop): then an id starting with "<id>-" or
        // "<id>.", the shortest such.
        return DesktopEntries.heuristicLookup(id) ?? DesktopEntries.applications.values.filter(e => e.id.startsWith(id + "-") || e.id.startsWith(id + ".")).sort((a, b) => a.id.length - b.id.length)[0] ?? null;
    }

    // The app's icon from its desktop file ("" = none).
    function appIcon(n): string {
        const icon = appEntry(n)?.icon ?? "";
        return icon === "" ? "" : AppIcons.source(icon);
    }

    function appName(n): string {
        return appEntry(n)?.name || n.app || "";
    }

    // Whether the history groups this app's entries per image (one group per
    // website): browsers (Category WebBrowser) and split_by_image, never
    // no_split.
    function splits(n): bool {
        const e = appEntry(n);
        const ids = [n.desktop_entry ?? "", e?.id ?? ""].filter(v => v !== "").map(v => v.replace(/\.desktop$/, ""));
        const norm = list => list.map(v => v.replace(/\.desktop$/, ""));
        if (ids.some(i => norm(_split[1]).includes(i)))
            return false;
        if (ids.some(i => norm(_split[0]).includes(i)))
            return true;
        return (e?.categories ?? []).includes("WebBrowser");
    }

    // Whether a notification comes from an MPRIS player's app (the stacks
    // look folds them into its media card): same desktop entry, or
    // the app's name is the player's identity.
    function fromPlayer(n, p): bool {
        // Spectra's own notifications (screenshots, recordings) are not the
        // music app's, though its MPRIS identity is "Spectra" too.
        if (!p || n.app === "spectra")
            return false;
        const entry = (p.desktopEntry ?? "").replace(/\.desktop$/, "");
        if (entry !== "" && (n.desktop_entry ?? "").replace(/\.desktop$/, "") === entry)
            return true;
        const id = (p.identity ?? "").toLowerCase();
        return id !== "" && (appName(n).toLowerCase() === id || (n.app ?? "").toLowerCase() === id);
    }

    function toggleDnd() {
        Daemon.send({
            type: "dnd",
            set: "toggle"
        });
    }

    // Relative time of a notification (`time`: unix seconds; `now`: ms).
    function ago(time: real, now: real): string {
        const s = Math.max(0, Math.floor(now / 1000 - time));
        if (s < 60)
            return "now";
        if (s < 3600)
            return Math.floor(s / 60) + "m";
        if (s < 86400)
            return Math.floor(s / 3600) + "h";
        return Math.floor(s / 86400) + "d";
    }

    // Clock time of a notification: the time of day within the last two
    // days, else the date.
    function clock(time: real, now: real): string {
        const d = new Date(time * 1000);
        return now - d.getTime() < 2 * 86400000 ? Qt.formatTime(d, "hh:mm") : Qt.formatDate(d, "d MMM");
    }

    readonly property int historyRev: Daemon.state?.history_rev ?? -1
    onHistoryRevChanged: {
        if (panelOpen)
            requestHistory();
    }

    function dismiss(id) {
        Daemon.send({
            type: "dismiss",
            id: id
        });
    }

    // "default" (a popup click, history's Open, Enter) activates.
    function invoke(id, key) {
        if (key === "default")
            activate(id);
        else
            Daemon.send({
                type: "invoke",
                id: id,
                action: key
            });
    }

    function _find(id): var {
        return popups.find(n => n.id === id) ?? (history ?? []).find(n => n.id === id) ?? null;
    }

    // The window classes the app may have: its desktop file's
    // StartupWMClass and id, the desktop-entry hint, the app name. The
    // daemon matches them (and the sender's pid) to a Hyprland window.
    function windowClasses(n): var {
        if (!n)
            return [];
        const e = appEntry(n);
        const all = [e?.startupClass ?? "", e?.id ?? "", n.desktop_entry ?? "", n.app ?? ""].map(c => c.replace(/\.desktop$/, "")).filter(c => c !== "");
        return all.filter((c, i) => all.indexOf(c) === i);
    }

    // Whether a click can take you somewhere: the app offers a default
    // action, or Spectra knows its desktop entry (its window).
    function canOpen(n): bool {
        return (n?.actions ?? []).some(a => a.key === "default") || appEntry(n) !== null;
    }

    // A click on a notification: the app's default action, its window
    // focused, closed and (unless [notifications.history] keep_clicked)
    // out of history.
    function activate(id) {
        Daemon.send({
            type: "activate",
            id: id,
            classes: windowClasses(_find(id))
        });
    }

    // Inline reply (KDE's `inline-reply`, `[notifications] reply`): one
    // field open at a time, kept here because the cards are rebuilt on
    // every state push. `replyPlace` is where it is open: "history", or
    // "popup:<screen>" (a popup is held on screen meanwhile). The text is
    // sent once and never kept.
    readonly property bool replyOn: Daemon.state?.notifications?.reply === true
    property int replyId: -1
    property string replyPlace: ""
    property string replyDraft: ""
    // The field closed (sent or cancelled): the history takes its keys back.
    signal replyEnded

    function canReply(n): bool {
        return replyOn && !shareHidden && (n?.actions ?? []).some(a => a.key === "inline-reply");
    }

    function replyPlaceholder(n): string {
        return n?.reply_placeholder || "Reply…";
    }

    function replying(n, place): bool {
        return replyId !== -1 && n?.id === replyId && replyPlace === place;
    }

    function startReply(id, place) {
        if (replyId !== -1)
            endReply();
        replyId = id;
        replyPlace = place;
        replyDraft = "";
        if (place.startsWith("popup"))
            _hold(id, true);
    }

    function endReply() {
        if (replyId === -1)
            return;
        if (replyPlace.startsWith("popup"))
            _hold(replyId, false);
        replyId = -1;
        replyPlace = "";
        replyDraft = "";
        replyEnded();
    }

    // Enter: the daemon sends it to the app and closes the notification.
    function sendReply() {
        if (replyId === -1 || replyDraft.trim() === "")
            return;
        Daemon.send({
            type: "reply",
            id: replyId,
            text: replyDraft
        });
        endReply();
    }

    function _hold(id, on) {
        Daemon.send({
            type: "popup_hold",
            id: id,
            on: on
        });
    }

    // The field goes with its notification, the panel, or a share.
    readonly property bool _replyGone: {
        if (replyId === -1)
            return false;
        if (shareHidden || !replyOn)
            return true;
        if (replyPlace === "history")
            return !panelOpen || !(history ?? []).some(n => n.id === replyId);
        if (replyPlace.startsWith("popup"))
            return !popups.some(n => n.id === replyId);
        return false;
    }
    on_ReplyGoneChanged: {
        if (_replyGone)
            endReply();
    }

    function remove(id) {
        Daemon.send({
            type: "delete",
            id: id
        });
    }

    function clear() {
        Daemon.send({
            type: "clear"
        });
    }

    function requestHistory() {
        Daemon.send({
            type: "history"
        });
    }

    // Privacy: no panel while a share is on or holding.
    readonly property bool shareHidden: Daemon.setting("privacy.notifications", Daemon.state?.share_hold === true || (Daemon.state?.modes ?? []).includes("sharing")) === true
    onShareHiddenChanged: {
        if (shareHidden)
            close();
    }

    function open() {
        if (shareHidden)
            return;
        panelScreen = Hyprland.focusedMonitor?.name ?? Quickshell.screens[0]?.name ?? "";
        panelOpen = true;
        requestHistory();
    }

    function close() {
        panelOpen = false;
    }

    function toggle() {
        if (panelOpen)
            close();
        else
            open();
    }

    // Image URL for a notification: its image, else its icon, else "".
    function imageSource(n) {
        const image = n.image ?? "";
        if (image.startsWith("/"))
            return "file://" + image;
        if (image.startsWith("file://"))
            return image;
        if (image !== "") {
            const p = Quickshell.iconPath(image, true);
            if (p !== "")
                return p;
        }
        const icon = n.icon ?? "";
        if (icon.startsWith("/"))
            return "file://" + icon;
        if (icon !== "")
            return AppIcons.source(icon);
        return "";
    }

    GlobalShortcut {
        appid: "spectra"
        name: "history"
        description: "Toggle the notification history"
        onPressed: root.toggle()
    }
}
