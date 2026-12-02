.pragma library

// The share picker's rules (123, SP1). Pure; tests in
// tools/share-picker-test.

// The sections, in order (keys 1-4).
const sections = ["screens", "windows", "workspaces", "region"];

// The outputs scaled into a w x h box, centred: [{name, x, y, w, h}] in box
// pixels, `gap` px trimmed off each side so neighbours don't touch.
function mapLayout(outputs, w, h, gap) {
    if (!outputs || outputs.length === 0 || w <= 0 || h <= 0)
        return [];
    const minX = Math.min(...outputs.map(o => o.x)), minY = Math.min(...outputs.map(o => o.y));
    const maxX = Math.max(...outputs.map(o => o.x + o.w)), maxY = Math.max(...outputs.map(o => o.y + o.h));
    const s = Math.min(w / (maxX - minX), h / (maxY - minY));
    const ox = (w - (maxX - minX) * s) / 2, oy = (h - (maxY - minY) * s) / 2;
    return outputs.map(o => ({
                name: o.name,
                x: Math.round(ox + (o.x - minX) * s + gap),
                y: Math.round(oy + (o.y - minY) * s + gap),
                w: Math.max(1, Math.round(o.w * s - 2 * gap)),
                h: Math.max(1, Math.round(o.h * s - 2 * gap))
            }));
}

// Screens left to right (then top to bottom): the arrow keys' order.
function screenOrder(outputs) {
    return outputs.map((o, i) => i).sort((a, b) => (outputs[a].x - outputs[b].x) || (outputs[a].y - outputs[b].y));
}

// The next index in a grid of `count` items, `cols` wide, after an arrow
// key ("left", "right", "up", "down"); stays inside.
function move(index, count, cols, key) {
    if (count <= 0)
        return -1;
    const i = Math.max(0, Math.min(index, count - 1));
    switch (key) {
    case "left":
        return Math.max(0, i - 1);
    case "right":
        return Math.min(count - 1, i + 1);
    case "up":
        return i - cols >= 0 ? i - cols : i;
    case "down":
        return i + cols < count ? i + cols : (Math.floor(i / cols) < Math.floor((count - 1) / cols) ? count - 1 : i);
    }
    return i;
}

// Windows whose class or title holds `query` (any case).
function filter(wins, query) {
    const q = (query ?? "").trim().toLowerCase();
    if (q === "")
        return wins;
    return wins.filter(w => w.cls.toLowerCase().indexOf(q) >= 0 || w.title.toLowerCase().indexOf(q) >= 0);
}

// The addresses that may get a thumbnail: known, and with a title no other
// listed window has (Hyprland names a window share by its title; the daemon
// can tell the picker's own copy from a share only when that title points
// at one window).
function capturable(wins) {
    const seen = {};
    for (const w of wins)
        seen[w.title] = (seen[w.title] ?? 0) + 1;
    return wins.filter(w => w.address !== "" && seen[w.title] === 1).map(w => w.address);
}

// Windows ordered: the focused workspace first, then by workspace id, the
// rest (unknown workspace) last; stable otherwise. `where` maps an address
// to {wsId, focused}.
function order(wins, where) {
    const rank = w => {
        const p = where[w.address];
        if (!p)
            return [2, 0];
        return [p.focused ? 0 : 1, p.wsId];
    };
    return wins.map((w, i) => [w, i]).sort((a, b) => {
        const ra = rank(a[0]), rb = rank(b[0]);
        return (ra[0] - rb[0]) || (ra[1] - rb[1]) || (a[1] - b[1]);
    }).map(p => p[0]);
}

// A region on one screen from a drag (screen-local px), clamped to it:
// {x, y, w, h} in whole px, or null when nothing is left.
function region(x1, y1, x2, y2, sw, sh) {
    const cx = v => Math.max(0, Math.min(sw, v)), cy = v => Math.max(0, Math.min(sh, v));
    const l = Math.round(cx(Math.min(x1, x2))), t = Math.round(cy(Math.min(y1, y2)));
    const r = Math.round(cx(Math.max(x1, x2))), b = Math.round(cy(Math.max(y1, y2)));
    if (r - l < 1 || b - t < 1)
        return null;
    return {
        x: l,
        y: t,
        w: r - l,
        h: b - t
    };
}

// The answer line's object for the wrapper (crates/share-picker).
function choice(section, item, restore) {
    switch (section) {
    case "screens":
        return {
            kind: "screen",
            output: item.name,
            restore: restore
        };
    case "windows":
        return {
            kind: "window",
            handle: item.handle,
            restore: restore
        };
    case "workspaces":
        return {
            kind: "workspace",
            id: item.id,
            restore: restore
        };
    case "region":
        return {
            kind: "region",
            output: item.output,
            x: item.x,
            y: item.y,
            w: item.w,
            h: item.h,
            restore: restore
        };
    }
    return null;
}

// The Share button's words for the selection.
function shareLabel(section, item) {
    if (!item)
        return "Share";
    switch (section) {
    case "screens":
        return "Share " + item.name;
    case "windows":
        return "Share this window";
    case "workspaces":
        return "Share workspace " + item.name;
    case "region":
        return "Share region";
    }
    return "Share";
}

// A workspace drawn from its windows (no still of a hidden workspace):
// `wins` [{x, y, w, h (global logical px), source, cls}] on output `out`
// ({x, y, w, h}) as fractions of it, clipped to it; windows outside are left
// out.
function mock(out, wins) {
    if (!out || out.w <= 0 || out.h <= 0)
        return [];
    const res = [];
    for (const w of wins) {
        const l = Math.max(0, (w.x - out.x) / out.w), t = Math.max(0, (w.y - out.y) / out.h);
        const r = Math.min(1, (w.x + w.w - out.x) / out.w), b = Math.min(1, (w.y + w.h - out.y) / out.h);
        if (r <= l || b <= t)
            continue;
        res.push({
            x: l,
            y: t,
            w: r - l,
            h: b - t,
            source: w.source ?? null,
            cls: w.cls ?? ""
        });
    }
    return res;
}
