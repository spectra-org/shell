pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import QtQuick
import "../../core"
import "streams.js" as Streams

// Media state, data only: MPRIS players, the active one, the controls and
// the pause rule (the daemon decides when; the shell pauses and resumes).
Singleton {
    id: root

    // Equal to MediaInfo::default(), used without a daemon.
    readonly property var defaultInfo: ({
            enable: true,
            player: "follow",
            prefer: [],
            widget: {
                enable: true,
                monitor: "media",
                monitors: [],
                position: "bottom-right",
                size: 360,
                show_idle: false,
                follow: "covered",
                follow_monitors: [],
                follow_targets: [],
                place: "float",
                dock: "panel",
                switcher: "bubbles",
                look: "app"
            },
            hidden: false,
            pause: false
        })
    readonly property var info: Daemon.state?.media ?? defaultInfo

    readonly property list<MprisPlayer> players: Mpris.players.values

    // Picked in the switcher. Kept until its player vanishes or another pick.
    property MprisPlayer pinned: null

    // dbusName -> time its isPlaying last turned true (the module's start
    // time for players already playing then).
    property var playedAt: ({})
    readonly property real startTime: Date.now()
    property bool started: false

    function contains(player) {
        for (let i = 0; i < players.length; i++) {
            if (players[i] === player)
                return true;
        }
        return false;
    }

    function stamp(player) {
        return playedAt[player.dbusName] ?? -1;
    }

    // Pinned -> preferred (player = "prefer") -> playing (started last) ->
    // played last -> first -> null.
    readonly property MprisPlayer active: {
        const list = players;
        if (pinned !== null && contains(pinned))
            return pinned;
        if (info.player === "prefer") {
            for (const id of info.prefer ?? []) {
                for (let i = 0; i < list.length; i++) {
                    if (list[i].identity === id)
                        return list[i];
                }
            }
        }
        let playing = null;
        let last = null;
        for (let i = 0; i < list.length; i++) {
            const p = list[i];
            if (p.isPlaying) {
                if (playing === null || stamp(p) > stamp(playing))
                    playing = p;
            } else if (stamp(p) >= 0 && (last === null || stamp(p) > stamp(last))) {
                last = p;
            }
        }
        return playing ?? last ?? list[0] ?? null;
    }

    function pin(player) {
        pinned = player ?? null;
    }

    onPlayersChanged: {
        if (pinned !== null && !contains(pinned))
            pinned = null;
    }

    // --- Switching ---------------------------------------------------------
    //
    // `[media.widget] switcher`: "bubbles" (default), "header", "tabs",
    // "chips", "dots", "below", "pill". Picking a player pins it.

    readonly property string switcher: info.widget?.switcher ?? "bubbles"
    // `[media.widget] look`: "app" (default), "cover", "lyrics".
    readonly property string look: ["cover", "app", "lyrics"].includes(info.widget?.look) ? info.widget.look : "app"

    // Spectra's own player.
    function isOwn(p) {
        return !!p && (p.dbusName === "org.mpris.MediaPlayer2.spectra" || p.identity === "Spectra");
    }

    function nameOf(p) {
        return (p?.identity || p?.dbusName) ?? "";
    }

    // "own" | "browser" | "video" | "other": the design picks a glyph.
    function kindOf(p) {
        if (!p)
            return "other";
        if (isOwn(p))
            return "own";
        const id = ((p.desktopEntry ?? "") + " " + (p.identity ?? "") + " " + (p.dbusName ?? "")).toLowerCase();
        if (/firefox|chrom|brave|vivaldi|librewolf|zen|edge|opera|epiphany|browser|qutebrowser|floorp|waterfox/.test(id))
            return "browser";
        if (/mpv|vlc|celluloid|totem|haruna|video|kodi|jellyfin/.test(id))
            return "video";
        return "other";
    }

    // The host of the track's page (xesam:url, http(s) only, "www." off),
    // or "". Shown only, never sent anywhere.
    function siteOf(p) {
        const url = String(p?.metadata?.["xesam:url"] ?? "");
        const m = /^https?:\/\/([^\/:?#]+)/i.exec(url);
        return m ? m[1].replace(/^www\./i, "") : "";
    }

    // The player's label in a switcher: its name, and for two players with
    // the same name the track's site, else a number in list order
    // ("Firefox · youtube.com", "Firefox 2"). `short`: the site alone
    // ("youtube.com", for chips).
    function labelOf(p, list, short) {
        const base = nameOf(p);
        const all = list ?? players;
        const same = [];
        for (let i = 0; i < all.length; i++) {
            if (nameOf(all[i]) === base)
                same.push(all[i]);
        }
        if (same.length < 2)
            return base;
        const site = siteOf(p);
        if (site !== "" && same.filter(q => siteOf(q) === site).length === 1)
            return short ? site : base + " · " + site;
        return base + " " + (same.indexOf(p) + 1);
    }

    // Pin the next (dir 1) or previous (dir -1) player after `from`
    // (default: the active one), wrapping.
    function step(dir, list, from) {
        const all = list ?? players;
        if (all.length === 0)
            return;
        let i = -1;
        const cur = from ?? active;
        for (let k = 0; k < all.length; k++) {
            if (all[k] === cur)
                i = k;
        }
        pin(all[((i < 0 ? 0 : i + dir) % all.length + all.length) % all.length]);
    }

    // Play or pause one player (the "below" and "pill" rows), not only the active one.
    function toggleOf(p) {
        if (info.enable && p?.canTogglePlaying)
            p.togglePlaying();
    }

    // The "pill" switcher's list: open on one place (a screen name).
    property string listOn: ""

    function openList(place) {
        listOn = place;
    }

    function closeList() {
        listOn = "";
    }

    // --- Volume: the player's PipeWire playback streams --------------------
    //
    // Not MPRIS Volume (browsers ignore it) and not the system's: the app's
    // own stream volume, as pavucontrol's Playback tab and YouTube's slider
    // move it. Which streams belong to a player: streams.js (by name; MPRIS
    // has no process id). Several (a browser's tabs) move together; the
    // control shows the loudest. Two-way: the nodes are tracked, so a change
    // elsewhere shows at once.

    // Audio playback streams (Stream/Output/Audio), tracked so their
    // properties (application.*) and volumes are bound.
    readonly property var outStreams: Pipewire.nodes.values.filter(n => n.isStream && n.type === PwNodeType.AudioOutStream)

    PwObjectTracker {
        objects: root.outStreams
    }

    // The player's stream nodes ([] when none matches or the module is off).
    function streamsOf(p) {
        if (!p || !info.enable)
            return [];
        const list = outStreams;
        const ids = Streams.match({
            identity: p.identity ?? "",
            desktopEntry: p.desktopEntry ?? "",
            dbusName: p.dbusName ?? "",
            trackTitle: p.trackTitle ?? "",
            own: isOwn(p)
        }, list.map(n => ({
                    id: n.id,
                    name: n.name ?? "",
                    props: n.properties ?? {}
                })));
        return list.filter(n => ids.includes(n.id));
    }

    // Usable stream nodes (ready, with audio). Fakes in the gallery are
    // plain {ready, audio: {volume, muted}} objects.
    function liveStreams(nodes) {
        return (nodes ?? []).filter(n => n && n.ready && n.audio);
    }

    // {volume, muted} the control shows: the loudest stream; muted when all are.
    function streamLevel(nodes) {
        return Streams.shown(liveStreams(nodes).map(n => ({
                    volume: n.audio.volume,
                    muted: n.audio.muted
                })));
    }

    function setStreamVolume(nodes, v) {
        if (!info.enable)
            return;
        const level = Math.max(0, Math.min(1, v));
        for (const n of liveStreams(nodes)) {
            n.audio.volume = level;
            // Raising it unmutes, as pavucontrol does.
            if (level > 0 && n.audio.muted)
                n.audio.muted = false;
        }
    }

    function stepStreamVolume(nodes, dir) {
        const now = streamLevel(nodes).volume;
        const next = Streams.stepped(now, dir);
        if (next !== now)
            setStreamVolume(nodes, next);
    }

    function toggleStreamMute(nodes) {
        if (!info.enable)
            return;
        const mute = !streamLevel(nodes).muted;
        for (const n of liveStreams(nodes))
            n.audio.muted = mute;
    }

    // One watcher per player: records when it starts playing and forgets it
    // (its time and any pending resume) when it vanishes.
    Instantiator {
        model: Mpris.players

        delegate: Connections {
            id: watcher

            required property MprisPlayer modelData
            // Set once, not bound: if the player goes first, a binding reads
            // "" in onDestruction and the cleanup is skipped.
            property string name: ""

            target: modelData

            function mark(time) {
                if (name === "")
                    return;
                const next = Object.assign({}, root.playedAt);
                next[name] = time;
                root.playedAt = next;
            }

            function onIsPlayingChanged() {
                if (watcher.modelData?.isPlaying)
                    watcher.mark(Date.now());
            }

            Component.onCompleted: {
                name = modelData?.dbusName ?? "";
                if (modelData?.isPlaying)
                    mark(root.started ? Date.now() : root.startTime);
            }

            Component.onDestruction: {
                if (name === "")
                    return;
                if (root.playedAt[name] !== undefined) {
                    const next = Object.assign({}, root.playedAt);
                    delete next[name];
                    root.playedAt = next;
                }
                if (root.pausedByUs.includes(name))
                    root.pausedByUs = root.pausedByUs.filter(n => n !== name);
            }
        }
    }

    Component.onCompleted: Qt.callLater(() => root.started = true)

    readonly property bool enabled: info.enable
    onEnabledChanged: {
        if (!enabled)
            closeList();
    }

    // --- Widget ------------------------------------------------------------

    // Largest screen by area (first on a tie): the widget's monitor when the
    // daemon resolved none (or is down).
    readonly property string largestScreen: {
        let best = null;
        for (const s of Quickshell.screens) {
            if (best === null || s.width * s.height > best.width * best.height)
                best = s;
        }
        return best?.name ?? "";
    }

    function widgetOn(name) {
        const w = info.widget;
        if (!info.enable || !w.enable || info.hidden || (active === null && !w.show_idle))
            return false;
        const list = w.monitors ?? [];
        return list.length > 0 ? list.includes(name) : name === largestScreen;
    }

    // --- Controls ----------------------------------------------------------

    // Position and length in seconds, -1 when unknown (kept and re-read by
    // PlayerClock, so browsers don't lose them).
    function positionOf(p) {
        return clock.positionOf(p);
    }
    function lengthOf(p) {
        return clock.lengthOf(p);
    }
    function hasProgress(p) {
        return !!p && positionOf(p) >= 0 && lengthOf(p) > 0;
    }

    // Take you to a player's window (only on your click).
    function focusPlayer(p) {
        focuser.open(p);
    }

    PlayerFocus {
        id: focuser
    }

    PlayerClock {
        id: clock
        player: root.active
        own: root.isOwn(root.active)
        players: root.players
    }

    function toggle() {
        if (info.enable && active?.canTogglePlaying)
            active.togglePlaying();
    }

    function next() {
        if (info.enable && active?.canGoNext)
            active.next();
    }

    function previous() {
        if (info.enable && active?.canGoPrevious)
            active.previous();
    }

    function stop() {
        if (info.enable && active?.canControl)
            active.stop();
    }

    function seekTo(fraction) {
        const p = active;
        if (!info.enable || !p || !p.canSeek || !hasProgress(p))
            return;
        const target = Math.max(0, Math.min(1, fraction)) * lengthOf(p);
        // Quickshell refuses to set a position it never read: seek by the
        // offset instead.
        if (p.positionSupported)
            p.position = target;
        else
            p.seek(target - positionOf(p));
        clock.seeked(p, target);
    }

    // Quickshell updates `position` only when positionChanged is emitted.
    Timer {
        interval: 1000
        repeat: true
        running: root.active?.isPlaying ?? false
        onTriggered: root.active?.positionChanged()
    }

    // --- Pause -------------------------------------------------------------
    // Edges of `state.media.pause` while a state exists: a daemon gone (null)
    // is no release, so locked music stays paused. The first pause:true is a
    // rising edge. Only players spectra paused (by dbusName) are resumed.
    // After each (re)connect a release waits 2 s: a fresh daemon sends
    // pause:false before the shell's lock and idle reports reach it, so a
    // daemon restart while locked must not resume. The hold's end re-checks.

    property bool pauseOn: false
    property var pausedByUs: []
    readonly property MediaRule rule: MediaRule {
        media: root
    }

    function applyPause() {
        const s = Daemon.state;
        if (s === null || s === undefined)
            return;
        const media = s.media ?? defaultInfo;
        const want = media.pause === true;
        if (want === pauseOn)
            return;
        if (!want && releaseHold.running)
            return;
        pauseOn = want;
        // enable = false: nothing acts; a pending resume is dropped.
        if (!media.enable) {
            pausedByUs = [];
            return;
        }
        if (want) {
            const names = [];
            for (let i = 0; i < players.length; i++) {
                const p = players[i];
                if (p.isPlaying && p.canPause) {
                    names.push(p.dbusName);
                    p.pause();
                }
            }
            pausedByUs = names;
        } else {
            for (let i = 0; i < players.length; i++) {
                const p = players[i];
                if (pausedByUs.includes(p.dbusName) && !p.isPlaying && p.canPlay)
                    p.play();
            }
            pausedByUs = [];
        }
    }

    Timer {
        id: releaseHold
        interval: 2000
        onTriggered: root.applyPause()
    }

    Connections {
        target: Daemon

        function onConnectedChanged() {
            if (Daemon.connected)
                releaseHold.restart();
        }

        function onStateChanged() {
            root.applyPause();
            root.rule.apply();
        }
    }

    // --- Shortcuts (appid "spectra") ----------------------------------------

    GlobalShortcut {
        appid: "spectra"
        name: "media_toggle"
        description: "Play or pause the active player"
        onPressed: root.toggle()
    }

    GlobalShortcut {
        appid: "spectra"
        name: "media_next"
        description: "Next track"
        onPressed: root.next()
    }

    GlobalShortcut {
        appid: "spectra"
        name: "media_prev"
        description: "Previous track"
        onPressed: root.previous()
    }

    GlobalShortcut {
        appid: "spectra"
        name: "media_stop"
        description: "Stop the active player"
        onPressed: root.stop()
    }
}
