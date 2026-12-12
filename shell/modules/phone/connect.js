.pragma library

// The devices' state as the shell reads it (state.connect, 170, 175): pure
// functions, shared by the bar entry, the menu, the lock and the launcher.
// The daemon sends the devices in the order (listed paired ones first:
// the main device, then the most recently in reach; or `[connect] devices`).

// The listed paired devices, in the order.
function listed(info) {
    return (info?.devices ?? []).filter(d => d.paired && d.listed);
}

function inReach(info) {
    return listed(info).filter(d => d.reachable);
}

// The first listed device in reach, else the first listed one (CE1).
function main(info) {
    const l = listed(info);
    return l.find(d => d.reachable) ?? l[0] ?? null;
}

// Devices asking to pair (one request card each).
function askers(info) {
    return (info?.devices ?? []).filter(d => asking(d));
}

// Devices in reach that could be paired, offered while nothing is paired.
function strangers(info) {
    const ds = info?.devices ?? [];
    if (ds.some(d => d.paired))
        return [];
    return ds.filter(d => !d.paired && d.reachable);
}

// The bar slot is empty: the app is off, or nothing paired, asking or in reach.
function empty(info) {
    return info?.enable !== true || (listed(info).length === 0 && askers(info).length === 0 && strangers(info).length === 0);
}

// The menu's device rows: in reach first, then the away ones (unless
// `away = "hide"`), at most `max_rows`; past it the last row gives way to
// "n more in Connect". {rows, more}
function menuRows(info) {
    const l = listed(info);
    const away = info?.away === "hide" ? [] : l.filter(d => !d.reachable);
    const all = l.filter(d => d.reachable).concat(away);
    const max = Math.max(1, info?.max_rows || 6);
    if (all.length <= max)
        return {
            rows: all,
            more: 0
        };
    return {
        rows: all.slice(0, max - 1),
        more: all.length - (max - 1)
    };
}

// The row the menu opens on: the main device (`named`; or one `[connect]
// devices` names) in reach, else `last` (the id chosen in the menu
// before), else the first row. Never by name alone.
function openOn(rows, last) {
    const named = rows.findIndex(d => d.named && d.reachable);
    if (named >= 0)
        return named;
    const before = last ? rows.findIndex(d => d.id === last) : -1;
    return before >= 0 ? before : 0;
}

// The lock's devices (LD1): every listed one with a battery, in reach
// (its charge) or away (it had one: last_charge), in the order, at most
// `max_rows`.
function lockDevices(info) {
    const max = Math.max(1, info?.max_rows || 6);
    return listed(info).filter(d => d.reachable ? charge(d) !== null : d.last_charge !== null && d.last_charge !== undefined).slice(0, max);
}

// We asked the device to pair; it answers on its screen.
function requested(d) {
    return d?.pairing === "requested";
}

// A pairing request from the device waits for an answer.
function asking(d) {
    return d?.pairing === "incoming";
}

// "4F2A 91C7" (the key both sides show).
function key(d) {
    return String(d?.key ?? "").replace(/(.{4})(?=.)/g, "$1 ");
}

// The charge while in reach (null: unknown or away).
function charge(d) {
    return d && d.reachable && d.battery ? d.battery.charge : null;
}

function charging(d) {
    return !!(d && d.reachable && d.battery && d.battery.charging);
}

// Low at or below this percent (peach).
const LOW = 15;

function low(d) {
    const c = charge(d);
    return c !== null && c <= LOW && !charging(d);
}

// The bar's top dot: a pairing request (yellow), else unread messages on
// any listed device (primary); "" none.
function dot(info) {
    if (askers(info).length > 0)
        return "yellow";
    return listed(info).some(d => (d.unread ?? 0) > 0) ? "primary" : "";
}

// The bar's low dot: some device in reach is low.
function anyLow(info) {
    return inReach(info).some(d => low(d));
}

// The kind's glyph (KDE Connect's types); a phone charging in reach shows
// mobile_charge.
function glyph(d) {
    switch (d?.kind) {
    case "phone":
        return charging(d) ? "mobile_charge" : "smartphone";
    case "tablet":
        return "tablet_android";
    case "laptop":
        return "laptop";
    case "desktop":
        return "desktop_windows";
    case "tv":
        return "tv";
    default:
        return "devices";
    }
}

// The network's strength in words ("5G · strong").
function network(d) {
    const n = d?.network;
    if (!n)
        return "";
    const words = ["no signal", "weak", "fair", "good", "strong"];
    return n.kind + " · " + (words[Math.max(0, Math.min(4, n.strength))]);
}

// "12 min ago" for the unreachable line ("" unknown).
function ago(ms, now) {
    if (!ms)
        return "";
    const m = Math.max(0, Math.round((now - ms) / 60000));
    if (m < 1)
        return "just now";
    if (m < 60)
        return m + " min ago";
    const h = Math.round(m / 60);
    if (h < 24)
        return h + " h ago";
    return Math.round(h / 24) + " d ago";
}

// A device row's second line.
function status(d, now) {
    if (!d)
        return "";
    if (asking(d))
        return "Wants to pair";
    if (requested(d))
        return "Requested… accept on the device";
    if (!d.paired)
        return d.reachable ? "Not paired" : "Not paired · away";
    if (!d.reachable) {
        const a = ago(d.last_seen_ms, now);
        return a ? "Unreachable · last seen " + a : "Unreachable";
    }
    const base = charging(d) ? "Charging" : "Reachable";
    return (d.unread ?? 0) > 0 ? base + " · " + d.unread + " unread" : base;
}

// The menu's action strip for a device (CM2): only what it offers; `on`
// whether it works now. {op, key, icon, text, on}
function actions(d) {
    if (!d || !d.paired)
        return [];
    const has = d.has ?? {};
    const can = d.can ?? {};
    const on = d.reachable === true;
    const all = [
        {
            op: "ping",
            key: "p",
            icon: "notifications_active",
            text: "Ping",
            has: has.ping || can.ping,
            on: on && can.ping
        },
        {
            op: "ring",
            key: "f",
            icon: "ring_volume",
            text: "Find",
            has: has.ring || can.ring,
            on: on && can.ring
        },
        {
            op: "send",
            key: "s",
            icon: "upload_file",
            text: "Send file",
            has: has.share || can.share,
            on: on && can.share
        },
        {
            op: "messages",
            key: "m",
            icon: "sms",
            text: "Messages",
            has: has.sms || can.sms,
            on: true
        },
        {
            op: "run",
            key: "r",
            icon: "terminal",
            text: "Run",
            has: has.commands || can.commands,
            on: true
        }
    ];
    return all.filter(a => a.has).map(a => ({
                op: a.op,
                key: a.key,
                icon: a.icon,
                text: a.text,
                on: !!a.on
            }));
}

// The launcher's rows (PF3) for every listed device: its actions while it
// is in reach, and the device itself (opens the menu).
function rows(info) {
    const out = [];
    for (const d of listed(info))
        out.push(...deviceRows(d));
    return out;
}

function deviceRows(d) {
    const out = [];
    const on = d.reachable;
    const can = d.can ?? {};
    const name = d.name;
    const add = (id, icon, n, desc, kw, ok) => {
        if (ok)
            out.push({
                id: "connect." + id + "." + d.id,
                op: id,
                device: d.id,
                icon: icon,
                name: n,
                description: desc,
                keywords: kw
            });
    };
    add("ring", "ring_volume", "Find " + name, "Ring it loudly, even on silent", ["find", "ring", "lost", String(d.kind)], on && can.ring);
    add("ping", "notifications_active", "Ping " + name, "Send a notification", ["ping", String(d.kind)], on && can.ping);
    add("send", "upload_file", "Send file to " + name + "…", "Pick files to send", ["send", "share", "file", String(d.kind)], on && can.share);
    add("messages", "sms", "Messages on " + name, (d.unread > 0 ? d.unread + " unread" : "SMS"), ["sms", "messages", "text"], (d.has ?? {}).sms || can.sms);
    const c = charge(d);
    add("popout", glyph(d), name, [c !== null ? c + " %" : "", d.network?.kind ?? "", on ? "reachable" : "unreachable"].filter(s => s !== "").join(" · "), ["connect", "battery", String(d.kind)], true);
    for (const cmd of (on && can.commands ? d.commands ?? [] : []))
        out.push({
            id: "connect.run." + d.id + "." + cmd.key,
            op: "run",
            arg: cmd.key,
            device: d.id,
            icon: "terminal",
            name: cmd.name,
            description: "Run on " + name,
            keywords: ["run", "command", String(d.kind)]
        });
    return out;
}
