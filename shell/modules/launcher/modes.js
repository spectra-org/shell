.pragma library

// Which launcher mode a search is in (095, LX1: prefixes only, as
// Caelestia). `prefix` (default ">") starts the commands; "<prefix>wall "
// (also "wallpaper " and "wallpapers ") the wallpapers; "=" forces the
// calculator. Everything else is apps (with an inline calculator row when
// the search is arithmetic). Returns {mode, rest}: rest is the search
// without its prefix.
//   mode: "apps" | "commands" | "wallpapers" | "calc"

const WALL_WORDS = ["wallpapers", "wallpaper", "wall"];

function parse(query, prefix) {
    const q = String(query ?? "");
    const p = prefix || ">";
    if (q.startsWith("="))
        return {
            mode: "calc",
            rest: q.slice(1)
        };
    if (!q.startsWith(p))
        return {
            mode: "apps",
            rest: q
        };
    const after = q.slice(p.length);
    for (const w of WALL_WORDS) {
        if (after.startsWith(w + " "))
            return {
                mode: "wallpapers",
                rest: after.slice(w.length + 1)
            };
    }
    return {
        mode: "commands",
        rest: after
    };
}

// The search that enters the wallpaper mode.
function wallpapers(prefix) {
    return (prefix || ">") + "wall ";
}

// Commands ranked for a search: the name starts with it, a word of the
// name or a keyword does, the name contains it. Empty: all, in order.
function rankCommands(commands, rest) {
    const needle = String(rest ?? "").trim().toLowerCase();
    if (needle === "")
        return commands.slice();
    const tier = c => {
        const n = (c.name ?? "").toLowerCase();
        if (n.startsWith(needle))
            return 0;
        if (n.split(/[^\p{L}\p{N}]+/u).some(w => w.startsWith(needle)))
            return 1;
        if ((c.keywords ?? []).some(k => k.toLowerCase().startsWith(needle)))
            return 2;
        if (n.includes(needle) || (c.description ?? "").toLowerCase().includes(needle))
            return 3;
        return -1;
    };
    return commands.map((c, i) => ({
                c: c,
                t: tier(c),
                i: i
            })).filter(r => r.t >= 0).sort((a, b) => a.t - b.t || a.i - b.i).map(r => r.c);
}

// Apps matched by their text (desktop keywords, generic name, comment) for a
// search that matched no app's name. Keywords first, then a word of the
// generic name or the comment, then a plain substring; then launch count,
// then name. Empty search: nothing.
function rankByText(apps, rest, count) {
    const needle = String(rest ?? "").trim().toLowerCase();
    if (needle === "")
        return [];
    const words = s => s.split(/[^\p{L}\p{N}]+/u);
    const tier = e => {
        const kws = (e.keywords ?? []).map(k => String(k).toLowerCase());
        const generic = (e.genericName ?? "").toLowerCase();
        const comment = (e.comment ?? "").toLowerCase();
        if (kws.some(k => words(k).some(w => w.startsWith(needle))))
            return 0;
        if ([generic, comment].some(s => words(s).some(w => w.startsWith(needle))))
            return 1;
        if (kws.some(k => k.includes(needle)) || generic.includes(needle) || comment.includes(needle))
            return 2;
        return -1;
    };
    return apps.map(e => ({
                e: e,
                t: tier(e)
            })).filter(r => r.t >= 0).sort((a, b) => a.t - b.t || count(b.e) - count(a.e) || (a.e.name ?? "").localeCompare(b.e.name ?? "")).map(r => r.e);
}
