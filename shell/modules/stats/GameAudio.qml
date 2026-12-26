pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import "../../contracts" as Contracts
import "../media/streams.js" as Streams
import "gamestreams.js" as G

// The game overlay's sound card: the game's own playback streams,
// the voice chat apps' (`[gaming.mixer] voice`) and the default mic. Like
// the media widget's volume: the apps' own stream volumes, as
// pavucontrol's Playback tab moves them; never the system's output. Data
// only. Which streams: gamestreams.js. Tracked only while the overlay is
// shown (`active`).
Singleton {
    id: root

    readonly property bool active: Stats.active
    readonly property var outStreams: active ? Pipewire.nodes.values.filter(n => n.isStream && n.type === PwNodeType.AudioOutStream) : []

    PwObjectTracker {
        objects: root.outStreams
    }

    function plain(list) {
        return list.map(n => ({
                    id: n.id,
                    name: n.name ?? "",
                    props: n.properties ?? {}
                }));
    }

    readonly property var gameIds: G.gameIds({
        pid: Stats.session?.pid ?? 0,
        names: [Stats.gameClass, Stats.gameName]
    }, plain(outStreams))
    readonly property var game: outStreams.filter(n => gameIds.includes(n.id))
    readonly property var voice: {
        const ids = G.voiceIds(Stats.voice, plain(outStreams), gameIds);
        return outStreams.filter(n => ids.includes(n.id));
    }
    // The voice app's name as configured ("" = none running).
    readonly property string voiceName: G.voiceName(Stats.voice, plain(voice))

    function live(nodes) {
        return (nodes ?? []).filter(n => n && n.ready && n.audio);
    }

    // {volume, muted}: the loudest stream; muted when all are.
    function level(nodes) {
        return Streams.shown(live(nodes).map(n => ({
                    volume: n.audio.volume,
                    muted: n.audio.muted
                })));
    }

    function setVolume(nodes, v) {
        const to = Math.max(0, Math.min(1, v));
        for (const n of live(nodes)) {
            n.audio.volume = to;
            if (to > 0 && n.audio.muted)
                n.audio.muted = false;
        }
    }

    function step(nodes, dir) {
        const now = level(nodes).volume;
        const next = Streams.stepped(now, dir);
        if (next !== now)
            setVolume(nodes, next);
    }

    function toggleMute(nodes) {
        const mute = !level(nodes).muted;
        for (const n of live(nodes))
            n.audio.muted = mute;
    }

    // The mic: the default source (audio@1).
    readonly property Contracts.Audio audio: Contracts.Audio {}
    readonly property bool micReady: audio.state.input?.ready ?? false
    readonly property real micVolume: micReady ? audio.state.input.volume : 0
    readonly property bool micMuted: micReady && audio.state.input.muted
    function setMic(v) {
        audio.setVolume(true, Math.max(0, Math.min(1, v)));
    }
    function toggleMic() {
        audio.setMuted(true, !micMuted);
    }
}
