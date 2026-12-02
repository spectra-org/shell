.pragma library

// Pure helpers of PlayerClock: reading a player's MPRIS
// Position and mpris:length from `dbus-send --print-reply ... GetAll`.

// {position, length} in seconds from GetAll's text (-1 when missing).
function parseGetAll(text) {
    const num = key => {
        const m = new RegExp('"' + key + '"\\s*\\)?\\s*variant\\s+(?:u?int(?:16|32|64)|double)\\s+(-?[0-9.e+]+)').exec(String(text ?? ""));
        const v = m ? Number(m[1]) : NaN;
        return Number.isFinite(v) && v >= 0 ? v / 1e6 : -1;
    };
    return {
        position: num("Position"),
        length: num("mpris:length")
    };
}

// The track's key: the player, its page or file, its title. A metadata
// update that drops mpris:length keeps the key, so the length is kept.
function keyOf(p) {
    if (!p)
        return "";
    return [p.dbusName ?? "", String(p.metadata?.["xesam:url"] ?? ""), p.trackTitle ?? ""].join("|");
}
