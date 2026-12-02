.pragma library
.import "../media/streams.js" as Streams

// Which PipeWire playback streams the game overlay's sound card moves.
// Pure, as streams.js (tools/game-test runs it).
//
// streams: [{id, name (node.name), props: {application.*, pipewire.sec.pid,
//          application.process.id, …}}], audio playback streams only
//
// gameIds(game, streams): the game's own streams.
//   game: {pid, names: [class, desktop name, …]}
//   1. By process: pipewire.sec.pid (what PipeWire saw on the socket) or
//      application.process.id equals the game window's pid. Proton games
//      open their audio in the same process as their window.
//   2. Else by name, as the media widget matches players (streams.js
//      rules 2-3): one of the game's names equals one of the stream's.
//   Nothing: [] (the slider stays dimmed).
//
// voiceIds(voice, streams, gameIds): streams of the voice chat apps
//   (`[gaming.mixer] voice`, e.g. "vesktop", "discord"), not the game's.

function gameIds(game, streams) {
    const list = streams ?? [];
    const pid = Number(game?.pid ?? 0);
    if (pid > 0) {
        const own = list.filter(s => {
            const p = s?.props ?? {};
            return Number(p["pipewire.sec.pid"]) === pid || Number(p["application.process.id"]) === pid;
        });
        if (own.length > 0)
            return own.map(s => s.id);
    }
    const names = [];
    for (const n of game?.names ?? [])
        names.push(...Streams.variants(n));
    if (names.length === 0)
        return [];
    return list.filter(s => Streams.streamNames(s).some(n => names.includes(n))).map(s => s.id);
}

function voiceIds(voice, streams, gameIds) {
    const names = [];
    for (const v of voice ?? [])
        names.push(...Streams.variants(v));
    const skip = gameIds ?? [];
    return (streams ?? []).filter(s => !skip.includes(s.id) && Streams.streamNames(s).some(n => names.includes(n))).map(s => s.id);
}

// The first voice app with a stream, by its configured name ("" = none).
function voiceName(voice, streams) {
    for (const v of voice ?? []) {
        const names = Streams.variants(v);
        if ((streams ?? []).some(s => Streams.streamNames(s).some(n => names.includes(n))))
            return String(v);
    }
    return "";
}
