.pragma library

// The phone's state as the shell reads it (state.connect, 170): pure
// functions, shared by the bar, the lock and the launcher.

// The phone Spectra shows: `device` (an id or a name) when set and known,
// else the first paired one in reach, else the first paired one (as the
// daemon's ConnectInfo::main).
function main(info) {
    const ds = info?.devices ?? [];
    const want = String(info?.device ?? "").trim().toLowerCase();
    if (want !== "") {
        const d = ds.find(d => d.id === info.device.trim() || String(d.name).toLowerCase() === want);
        if (d)
            return d;
    }
    const paired = ds.filter(d => d.paired);
    return paired.find(d => d.reachable) ?? paired[0] ?? null;
}

// The device the bar entry and the popout show: `main`, else (nothing
// paired yet) a new phone asking to pair. The Accept/Reject card shows
// for any asking device on its own.
function shown(info) {
    return main(info) ?? (info?.devices ?? []).find(d => asking(d)) ?? null;
}

// Devices in reach that could be paired, listed while nothing is paired.
function strangers(info) {
    const ds = info?.devices ?? [];
    if (ds.some(d => d.paired))
        return [];
    return ds.filter(d => !d.paired && d.reachable);
}

// We asked the device to pair; it answers on its screen.
function requested(d) {
    return d?.pairing === "requested";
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

// Low below this percent (the bar's and the popout's peach).
const LOW = 15;

function low(d) {
    const c = charge(d);
    return c !== null && c <= LOW && !charging(d);
}

// A pairing request from the phone waits for an answer.
function asking(d) {
    return d?.pairing === "incoming";
}

// Some device asks to pair (the bar's dot): the main one or another.
function anyAsking(info) {
    return (info?.devices ?? []).some(d => asking(d));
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

// The header's second line.
function status(d, now) {
    if (!d)
        return "";
    if (asking(d))
        return "Wants to pair";
    if (requested(d))
        return "Requested… accept on the phone";
    if (!d.paired)
        return d.reachable ? "Not paired" : "Not paired · away";
    if (!d.reachable) {
        const a = ago(d.last_seen_ms, now);
        return a ? "Unreachable · last seen " + a : "Unreachable";
    }
    return charging(d) ? "Charging" : "Reachable";
}

// The launcher's rows for the phone (PF3): one per action while it is in
// reach, and the phone itself (opens the popout). `files`: Files is there
// for "Send file".
function rows(d, files) {
    if (!d || !d.paired)
        return [];
    const out = [];
    const on = d.reachable;
    const can = d.can ?? {};
    const name = d.name;
    const add = (id, icon, n, desc, kw, ok) => {
        if (ok)
            out.push({
                id: "connect." + id,
                op: id,
                device: d.id,
                icon: icon,
                name: n,
                description: desc,
                keywords: kw
            });
    };
    add("ring", "ring_volume", "Find " + name, "Ring it loudly, even on silent", ["find", "ring", "lost", "phone"], on && can.ring);
    add("ping", "notifications_active", "Ping " + name, "Send a notification", ["ping", "phone"], on && can.ping);
    add("send", "upload_file", "Send file to " + name + "…", "Pick files in Files", ["send", "share", "file", "phone"], on && can.share && files);
    add("messages", "sms", "Messages", (d.unread > 0 ? d.unread + " unread · " : "") + name, ["sms", "messages", "text", "phone"], true);
    const c = charge(d);
    add("popout", "smartphone", name, [c !== null ? c + " %" : "", d.network?.kind ?? "", on ? "reachable" : "unreachable"].filter(s => s !== "").join(" · "), ["phone", "battery", String(d.kind)], true);
    for (const cmd of (on && can.commands ? d.commands ?? [] : []))
        out.push({
            id: "connect.run." + cmd.key,
            op: "run",
            arg: cmd.key,
            device: d.id,
            icon: "terminal",
            name: cmd.name,
            description: "Run on " + name,
            keywords: ["phone", "run", "command"]
        });
    return out;
}
