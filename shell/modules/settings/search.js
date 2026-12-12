.pragma library

// The settings window's search (178, SE1's results) and its read-only
// config rows. `index` is options.json (tools/nix-options/gen writes it from
// the Rust config types): {files: {<file>: {nix, toml}}, pages: {<page>:
// [{l, f, k}]}, options: [{f, k, t, d, v}]}.
//   results(query, pages, items, index, sharing): the rail's rows,
//       [{id, icon, title, sub, group, page, option}] in three groups:
//       Pages (by name), Items (networks, Bluetooth, Connect devices,
//       accounts: one notice instead while sharing) and config options (by
//       key and doc text; `page` "" when no present page shows it)
//   items(sources): the things inside the pages, from {networks, bluetooth,
//       devices, accounts}
//   rows(page, index, set, source, sharing, hit): a page's read-only rows,
//       [{label, value, set, name, hit, file, key}]; `hit` ({f, k}) a config
//       hit shown first when the page doesn't have it
//   pageOf(hit, index): the page showing that option ("" for none)
//   optionRow(hit, index, set, source, sharing): one option's read-only
//       row (a hit no present page shows opens it in the results)

const MAX_OPTIONS = 40;

function has(text, q) {
    return String(text ?? "").toLowerCase().includes(q);
}

function items(s) {
    const out = [];
    for (const n of s.networks ?? [])
        out.push({
            page: "wifi",
            icon: "wifi",
            title: n.name,
            sub: "Wi-Fi · " + (n.current ? "connected" : n.known ? "saved" : "in reach")
        });
    for (const d of s.bluetooth ?? [])
        out.push({
            page: "bluetooth",
            icon: "bluetooth",
            title: d.name,
            sub: "Bluetooth · " + (d.connected ? "connected" : d.paired ? "paired" : "in reach")
        });
    for (const d of s.devices ?? [])
        out.push({
            page: "devices",
            icon: "smartphone",
            title: d.name,
            sub: "Devices · " + (d.paired ? "paired" : "in reach")
        });
    for (const a of s.accounts ?? [])
        out.push({
            page: a.page,
            icon: "account_circle",
            title: a.name,
            sub: a.app + " · account"
        });
    return out;
}

function optionTitle(o) {
    return o.f === "spectra" ? o.k : o.f + ": " + o.k;
}

function results(query, pages, things, index, sharing) {
    const q = query.trim().toLowerCase();
    if (q === "")
        return [];
    const out = [];
    for (const p of pages)
        if (has(p.title, q))
            out.push({
                id: "page:" + p.id,
                icon: p.icon,
                title: p.title,
                sub: p.group || "Spectra",
                group: "Pages",
                page: p.id
            });
    if (sharing)
        out.push({
            id: "",
            icon: "visibility_off",
            title: "Names hidden",
            sub: "Networks, devices and accounts while sharing",
            group: "Items"
        });
    else
        for (const it of things)
            if (has(it.title, q))
                out.push(Object.assign({
                    id: "item:" + it.page + ":" + it.title,
                    group: "Items"
                }, it));
    const present = new Set(pages.map(p => p.id));
    const opts = index?.options ?? [];
    const spaced = k => k.replace(/[._]/g, " ");
    // Keys that start with the query first (`theme` before `music.theme…`).
    const starts = o => o.k.toLowerCase().startsWith(q) ? 0 : 1;
    const byKey = opts.filter(o => has(o.k, q) || has(spaced(o.k), q)).sort((a, b) => starts(a) - starts(b));
    const byDoc = opts.filter(o => !byKey.includes(o) && has(o.d, q));
    for (const o of byKey.concat(byDoc).slice(0, MAX_OPTIONS))
        out.push({
            id: "option:" + o.f + ":" + o.k,
            icon: "description",
            title: optionTitle(o),
            sub: o.d,
            group: "Set in config · read-only",
            page: present.has(pageOf(o, index)) ? pageOf(o, index) : "",
            option: {
                f: o.f,
                k: o.k
            }
        });
    return out;
}

function pageOf(hit, index) {
    const pages = index?.pages ?? {};
    for (const p in pages)
        if (pages[p].some(r => r.f === hit.f && r.k === hit.k))
            return p;
    return "";
}

function lookup(obj, key) {
    let v = obj;
    for (const part of key.split(".")) {
        if (v === null || typeof v !== "object" || !(part in v))
            return undefined;
        v = v[part];
    }
    return v;
}

function show(v) {
    if (v === null || v === undefined)
        return "not set";
    if (typeof v === "boolean")
        return v ? "on" : "off";
    if (Array.isArray(v)) {
        if (v.length === 0)
            return "none";
        return v.every(x => typeof x !== "object") ? v.join(", ") : v.length + (v.length === 1 ? " entry" : " entries");
    }
    if (typeof v === "object") {
        const n = Object.keys(v).length;
        return n === 0 ? "none" : n + (n === 1 ? " entry" : " entries");
    }
    return String(v);
}

// How to change it: home-manager's option, else the TOML key (`[theme]
// scheme`; an app's file named after it).
function nameOf(o, index, source) {
    const file = index?.files?.[o.f] ?? {};
    if (source === "nix")
        return (file.nix ?? "") + "." + o.k;
    const parts = o.k.split(".");
    const key = parts.pop();
    const toml = parts.length > 0 ? "[" + parts.join(".") + "] " + key : key;
    return o.f === "spectra" ? toml : toml + " · " + (file.toml ?? o.f + ".toml");
}

function rows(page, index, set, source, sharing, hit) {
    const opts = index?.options ?? [];
    const find = (f, k) => opts.find(o => o.f === f && o.k === k);
    const list = (index?.pages?.[page] ?? []).map(r => ({
                l: r.l,
                f: r.f,
                k: r.k
            }));
    if (hit && pageOf(hit, index) === page && !list.some(r => r.f === hit.f && r.k === hit.k))
        list.unshift({
            l: "",
            f: hit.f,
            k: hit.k
        });
    const out = [];
    for (const r of list) {
        const o = find(r.f, r.k);
        if (o)
            out.push(rowOf(o, r.l, index, set, source, sharing, hit));
    }
    return out;
}

function optionRow(hit, index, set, source, sharing) {
    const o = (index?.options ?? []).find(x => x.f === hit.f && x.k === hit.k);
    return o ? rowOf(o, "", index, set, source, sharing, null) : null;
}

function rowOf(o, label, index, set, source, sharing, hit) {
    const mine = o.f === "spectra";
    const v = mine ? lookup(set ?? {}, o.k) : undefined;
    const open = ["bool", "num", "enum"].includes(o.t);
    let value;
    if (!mine)
        value = "in " + (index.files?.[o.f]?.toml ?? o.f + ".toml");
    else if (sharing && !open)
        value = "Hidden while sharing";
    else
        value = show(v === undefined ? o.v : v);
    return {
        label: label || o.k,
        value: value,
        set: v !== undefined,
        name: nameOf(o, index, source),
        hit: !!hit && hit.f === o.f && hit.k === o.k,
        file: o.f,
        key: o.k
    };
}
