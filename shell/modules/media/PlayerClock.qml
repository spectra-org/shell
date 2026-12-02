pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "clock.js" as Clock

// A player's position and length that don't get lost.
// Quickshell re-reads Position only at a playback status or track change
// and extrapolates in between; a failed read leaves positionSupported false
// until the next pause/play, and a Metadata update without mpris:length
// drops the length. Zen (read from a real session bus) answers Position 0
// and no length while a page has no timeline, and drops the length (and
// answers 0) on later Metadata updates of the same track. So for the
// watched player (not Spectra's own, which is reliable):
//   - the length is kept per track (Clock.keyOf) once known;
//   - the position is an anchor (a real value, the time it was read)
//     counted on at the player's rate while it plays, frozen while paused;
//     reads of Position (dbus-send GetAll on every metadata change,
//     play/pause and every second or two while playing) above 0 re-anchor
//     it; a seek (ours, or a jump in Quickshell's position) too;
//   - Position 0 while playing for a track that has an anchor is ignored
//     (the drop above); for one without, it means "no timeline": no times
//     (not 0:00 and not Quickshell's count from 0);
//   - a real track change (another key) starts over.
//   player:  the MprisPlayer to watch (Media.active)
//   own:     it is Spectra's own player (no reads)
//   players: all players (the debug log)
//   positionOf(p), lengthOf(p): seconds, -1 when unknown
//   seeked(p, seconds): we moved the position
Item {
    id: root

    property var player: null
    property bool own: false
    property var players: []

    // Bumped by every read and every second while playing (bindings).
    property int tick: 0
    property var lengths: ({})
    // The watched track's anchor (anchorKey "" = none) and "no timeline".
    property string anchorKey: ""
    property real anchorPos: 0
    property real anchorAt: 0
    property string frozenKey: ""
    property int zeroReads: 0
    // Quickshell's position at the last tick, to see a seek (a jump).
    property real lastQs: -1
    property real lastQsAt: 0
    // SPECTRA_MEDIA_DEBUG=1: a log line per read and per player every 5 s
    // (identity and numbers only, never titles or addresses).
    readonly property bool debug: Quickshell.env("SPECTRA_MEDIA_DEBUG") === "1"

    readonly property string key: Clock.keyOf(player)
    readonly property bool watching: player !== null && !own && (player.dbusName ?? "") !== ""
    readonly property bool anchored: watching && anchorKey === key

    function rateOf(p) {
        return p?.isPlaying ? (p.rate > 0 ? p.rate : 1) : 0;
    }
    function remember(k, len) {
        if (k === "" || !(len > 0) || lengths[k] === len)
            return;
        const next = Object.assign({}, lengths);
        next[k] = len;
        const keys = Object.keys(next);
        if (keys.length > 64)
            delete next[keys[0]];
        lengths = next;
    }
    function quickLength(p) {
        return p && p.lengthSupported && p.length > 0 ? p.length : -1;
    }
    function lengthOf(p) {
        tick;
        const q = quickLength(p);
        if (q > 0)
            return q;
        return lengths[Clock.keyOf(p)] ?? -1;
    }
    function anchoredPosition() {
        return anchorPos + rateOf(player) * (Date.now() - anchorAt) / 1000;
    }
    function positionOf(p) {
        tick;
        if (!p)
            return -1;
        if (p === player && anchored) {
            const len = lengthOf(p);
            const pos = anchoredPosition();
            return len > 0 ? Math.min(pos, len) : pos;
        }
        if (p === player && watching && frozenKey === key)
            return -1;
        return p.positionSupported ? p.position : -1;
    }
    function anchor(pos) {
        anchorKey = key;
        anchorPos = pos;
        anchorAt = Date.now();
        frozenKey = "";
        tick++;
    }
    function seeked(p, pos) {
        if (p === player && watching)
            anchor(pos);
    }
    function refresh() {
        if (!watching || reader.running)
            return;
        reader.forKey = key;
        reader.command = ["dbus-send", "--session", "--print-reply", "--reply-timeout=800", "--dest=" + player.dbusName, "/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties.GetAll", "string:org.mpris.MediaPlayer2.Player"];
        reader.running = true;
    }
    // A jump in Quickshell's position (a Seeked signal, a re-read at play)
    // re-anchors an anchored track; a fall to near 0 does not (Zen's 0).
    function checkJump() {
        const p = player;
        if (!anchored || !p.positionSupported) {
            lastQs = -1;
            return;
        }
        const now = Date.now();
        const qs = p.position;
        if (lastQs >= 0) {
            const expected = lastQs + rateOf(p) * (now - lastQsAt) / 1000;
            if (Math.abs(qs - expected) > 2 && qs > 1 && Math.abs(qs - anchoredPosition()) > 2)
                anchor(qs);
        }
        lastQs = qs;
        lastQsAt = now;
    }

    onKeyChanged: {
        zeroReads = 0;
        lastQs = -1;
        refresh();
    }
    onPlayerChanged: refresh()

    Connections {
        target: root.player
        ignoreUnknownSignals: true
        function onMetadataChanged() {
            root.remember(root.key, root.quickLength(root.player));
            root.refresh();
        }
        function onLengthChanged() {
            root.remember(root.key, root.quickLength(root.player));
        }
        // Freeze or resume the anchored count where it stands.
        function onIsPlayingChanged() {
            if (root.anchored) {
                root.anchorPos = root.anchorPos + (root.player.isPlaying ? 0 : (root.player.rate > 0 ? root.player.rate : 1) * (Date.now() - root.anchorAt) / 1000);
                root.anchorAt = Date.now();
            }
            root.lastQs = -1;
            root.refresh();
        }
    }

    // Debug: what Quickshell and the clock say for every player.
    Timer {
        interval: 5000
        repeat: true
        running: root.debug
        onTriggered: {
            for (const p of root.players)
                console.log("media: player " + p.identity + " playing=" + p.isPlaying + " quickshell posSupported=" + p.positionSupported + " lenSupported=" + p.lengthSupported + " pos=" + p.position.toFixed(1) + " len=" + p.length.toFixed(1) + " | shown pos=" + root.positionOf(p).toFixed(1) + " len=" + root.lengthOf(p).toFixed(1) + (p === root.player ? (root.anchored ? " (watched, anchored)" : " (watched)") : "") + " at " + Date.now());
        }
    }

    Timer {
        // Twice a second while something is missing, once when anchored,
        // every 2 s for a player without a timeline.
        interval: root.frozenKey === root.key ? 2000 : root.anchored && root.lengthOf(root.player) > 0 ? 1000 : 500
        repeat: true
        running: root.player?.isPlaying ?? false
        onTriggered: {
            root.checkJump();
            root.tick++;
            root.refresh();
        }
    }

    Process {
        id: reader
        property string forKey: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const r = Clock.parseGetAll(text);
                if (reader.forKey !== root.key)
                    return;
                root.remember(reader.forKey, r.length);
                const playing = root.player?.isPlaying ?? false;
                root.zeroReads = playing && r.position === 0 ? root.zeroReads + 1 : 0;
                let note = "";
                if (r.position > 0) {
                    root.anchor(r.position);
                } else if (r.position === 0 && !root.anchored) {
                    // Without an anchor: a real start at 0 has a length and
                    // moves on by the next read; else no timeline.
                    if (!playing || (root.lengthOf(root.player) > 0 && root.zeroReads < 2)) {
                        root.anchor(0);
                    } else {
                        root.frozenKey = root.key;
                        note = " (no timeline)";
                    }
                } else if (r.position === 0) {
                    note = " (0 ignored: anchored)";
                }
                if (root.debug)
                    console.log("media: clock " + (root.player?.identity ?? "?") + " read pos=" + r.position + " len=" + r.length + note + " | shown pos=" + root.positionOf(root.player).toFixed(1) + " len=" + root.lengthOf(root.player).toFixed(1) + " | quickshell posSupported=" + root.player?.positionSupported + " lenSupported=" + root.player?.lengthSupported + " pos=" + (root.player?.position ?? -1).toFixed(1) + " at " + Date.now());
                root.tick++;
            }
        }
    }
}
