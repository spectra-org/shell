.pragma library

// Text for the game overlay. Pure (tools/game-test runs it).

// Seconds -> "0:42", "12:03", "1:42:10".
function duration(s) {
    const t = Math.max(0, Math.floor(Number(s) || 0));
    const h = Math.floor(t / 3600), m = Math.floor(t / 60) % 60, sec = t % 60;
    const two = v => (v < 10 ? "0" : "") + v;
    return h > 0 ? h + ":" + two(m) + ":" + two(sec) : m + ":" + two(sec);
}

// The session's time on screen and away: started/away_since are unix
// seconds, now ms (Date.now()).
function sessionTime(session, nowMs) {
    if (!session)
        return "";
    const end = session.away_since ?? Math.floor(nowMs / 1000);
    return duration(end - session.started);
}

// A number with `digits` decimals, or "--".
function num(v, digits) {
    return v === null || v === undefined || !isFinite(v) ? "--" : Number(v).toFixed(digits ?? 0);
}

// "11.2 / 24" (GB), "--" when unknown.
function vram(used, total) {
    if (used === null || used === undefined)
        return "--";
    const t = total === null || total === undefined ? "" : " / " + (total >= 10 ? Math.round(total) : Number(total).toFixed(1));
    return Number(used).toFixed(1) + t;
}

// 0..1 for a meter, null when unknown.
function frac(v, max) {
    return v === null || v === undefined || !(max > 0) ? null : Math.max(0, Math.min(1, v / max));
}

// The frame-time graph's points: graph (per second, ms or null) -> [{x, y}]
// in 0..1 (x left = oldest, y 0 = top); ms above `top` clip at the top.
function graphPoints(graph, top) {
    const g = graph ?? [];
    const n = g.length;
    const out = [];
    for (let i = 0; i < n; i++) {
        if (g[i] === null || g[i] === undefined)
            continue;
        out.push({
            x: n > 1 ? i / (n - 1) : 1,
            y: 1 - Math.min(1, g[i] / top)
        });
    }
    return out;
}

// The graph's top: a 33.3 ms (30 fps) floor so a smooth game sits low,
// else the worst frame rounded up to the next 10 ms.
function graphTop(maxMs) {
    const m = Number(maxMs) || 0;
    return Math.max(33.3, Math.ceil(m / 10) * 10);
}
