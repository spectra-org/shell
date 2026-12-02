.pragma library

// Which PipeWire playback streams belong to an MPRIS player. Pure: no
// Quickshell, no QML types, so a test can call it
// (tools/stream-test). MPRIS doesn't say which process a player is, and
// Quickshell doesn't expose the D-Bus connection's process id, so the match
// is by name:
//
// player:  {identity, desktopEntry, dbusName, trackTitle, own}
//          own: Spectra's own player; its audio is mpv's stream
// streams: [{id, name (node.name), props: {application.name,
//          application.process.binary, application.icon-name,
//          application.id, pipewire.access.portal.app_id, media.name}}],
//          audio playback streams only (the caller filters)
// returns  the ids of the player's streams, in the given order ([]: none)
//
// Rules:
// 1. The player's names, in tiers, most telling first: the desktop entry
//    ("zen", "org.mozilla.firefox" also "firefox"), the bus name's app part
//    ("org.mpris.MediaPlayer2.firefox.instance_1_96" -> "firefox"), then the
//    identity ("Mozilla zen" -> "mozilla zen", "mozilla", "zen"). The own
//    player: "spectra", then "mpv", before its other names.
// 2. A stream's names: application.process.binary, application.name,
//    application.icon-name, application.id, the portal app id, node.name.
// 3. Both lower case, without a leading ".", a ".desktop", "-wrapped",
//    "-bin" or "-beta"/"-browser" ending; a reverse-DNS id also counts by its
//    last part.
// 4. The first tier with any equal name wins; the later tiers aren't tried
//    (Zen's bus name says "firefox": its desktop entry "zen" decides first,
//    so a Firefox running beside it isn't picked up).
// 5. Several streams (a browser's tabs): when the track title is in some of
//    their media.name (Firefox names a tab's stream by the page title), only
//    those; else all of them, moved together.
// 6. Nothing equal: [] (the control stays dimmed). No substring guesses:
//    "fire" never matches "firefox".

function norm(s) {
    let v = String(s ?? "").trim().toLowerCase();
    v = v.replace(/^\.+/, "").replace(/\.desktop$/, "");
    let prev = "";
    while (prev !== v) {
        prev = v;
        v = v.replace(/-(wrapped|wrapp|bin|beta|browser)$/, "");
    }
    return v;
}

// A name and, for a reverse-DNS id, its last part.
function variants(s) {
    const v = norm(s);
    if (v === "")
        return [];
    const out = [v];
    if (/^[a-z0-9_-]+(\.[a-z0-9_-]+){2,}$/.test(v)) {
        const last = norm(v.slice(v.lastIndexOf(".") + 1));
        if (last !== "" && !out.includes(last))
            out.push(last);
    }
    return out;
}

function busApp(dbusName) {
    const m = /^org\.mpris\.MediaPlayer2\.([^.]+)/.exec(String(dbusName ?? ""));
    return m ? m[1] : "";
}

// The player's name tiers (rule 1), each a list of normalised names.
function playerTiers(p) {
    const tiers = [];
    if (p?.own)
        tiers.push(["spectra"], ["mpv"]);
    tiers.push(variants(p?.desktopEntry));
    tiers.push(variants(busApp(p?.dbusName)));
    const id = norm(p?.identity);
    const words = id === "" ? [] : [id].concat(id.split(/\s+/).filter(w => w !== id));
    tiers.push(words);
    return tiers.filter(t => t.length > 0);
}

const streamKeys = ["application.process.binary", "application.name", "application.icon-name", "application.id", "pipewire.access.portal.app_id"];

function streamNames(s) {
    const out = [];
    const props = s?.props ?? {};
    for (const k of streamKeys)
        out.push(...variants(props[k]));
    out.push(...variants(s?.name));
    return out;
}

function match(player, streams) {
    const list = streams ?? [];
    if (!player || list.length === 0)
        return [];
    const names = list.map(streamNames);
    let found = [];
    for (const tier of playerTiers(player)) {
        found = list.filter((s, i) => names[i].some(n => tier.includes(n)));
        if (found.length > 0)
            break;
    }
    if (found.length > 1) {
        const title = String(player.trackTitle ?? "").trim().toLowerCase();
        if (title !== "") {
            const same = found.filter(s => String(s?.props?.["media.name"] ?? "").toLowerCase().includes(title));
            if (same.length > 0)
                found = same;
        }
    }
    return found.map(s => s.id);
}

// What the control shows for a set of streams ({volume, muted}): the
// loudest one's level; muted only when all are.
function shown(levels) {
    const list = levels ?? [];
    if (list.length === 0)
        return {
            volume: 0,
            muted: false
        };
    let volume = 0;
    let muted = true;
    for (const l of list) {
        volume = Math.max(volume, Number(l.volume) || 0);
        muted = muted && !!l.muted;
    }
    return {
        volume: volume,
        muted: muted
    };
}

// The level a wheel step sets: 5 % steps within 0..1; above 100 % (set in
// pavucontrol) a step up leaves it, a step down goes to 95 %.
function stepped(volume, dir) {
    const v = Number(volume) || 0;
    if (dir > 0 && v >= 1)
        return v;
    return Math.max(0, Math.min(1, Math.min(v, 1) + 0.05 * dir));
}
