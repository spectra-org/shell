.pragma library

// Which tray group entry names which tray item. SNI ids are not stable
// (Electron: "Signal_status_icon_1", the number counts instances), so an
// entry matches an item by its exact id, by app key (both sides
// normalised: "signal-desktop", "Signal", "Signal_status_icon_1" are all
// "signal"), or by a glob (* and ?, any case) over the id and the title.

// The app key: lower case, no ".desktop", no Electron "_status_icon_<n>",
// no trailing instance number, a reverse-DNS id's last part
// ("com.rtosta.zapzap"), spaces and underscores as "-", no "-desktop".
function appKey(s) {
    let k = String(s ?? "").trim().toLowerCase();
    k = k.replace(/\.desktop$/, "");
    k = k.replace(/[_-]status[_-]?icon([_-]?\d+)?$/, "");
    k = k.replace(/[_-]\d+$/, "");
    if (!/\s/.test(k) && k.split(".").length >= 3)
        k = k.split(".").pop();
    k = k.replace(/[\s_]+/g, "-");
    k = k.replace(/-desktop$/, "");
    return k;
}

function isGlob(entry) {
    return /[*?]/.test(entry);
}

function globRegex(entry) {
    const body = entry.replace(/[.+^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*").replace(/\?/g, ".");
    return new RegExp("^" + body + "$", "i");
}

// Does config entry `entry` name `item` ({id, title})?
function matches(entry, item) {
    const id = item?.id ?? "";
    const title = item?.title ?? "";
    if (entry === id)
        return true;
    if (isGlob(entry)) {
        const re = globRegex(entry);
        return re.test(id) || (title !== "" && re.test(title));
    }
    const k = appKey(entry);
    return k !== "" && (k === appKey(id) || (title !== "" && k === appKey(title)));
}

// The desktop entry ({id, name, startupClass, command, categories}) an
// item belongs to, or null. The tray gives no PID, so the process is
// found through the entry: the item's id or title (app keys) against, in
// this order, the entry's file name, StartupWMClass, Exec program, Name.
// The first rank with a hit wins; no prefix guessing.
function entryFor(item, apps) {
    const keys = [appKey(item?.id ?? ""), appKey(item?.title ?? "")].filter(k => k !== "");
    if (keys.length === 0)
        return null;
    const exe = a => {
        const c = (a.command ?? []).filter(w => w !== "" && !/^%/.test(w));
        const i = c.findIndex(w => w.split("/").pop() !== "env");
        return i < 0 ? "" : c[i].split("/").pop();
    };
    const ranks = [a => appKey(a.id), a => appKey(a.startupClass), a => appKey(exe(a)), a => appKey(a.name)];
    for (const rank of ranks) {
        const hit = (apps ?? []).find(a => rank(a) !== "" && keys.includes(rank(a)));
        if (hit)
            return hit;
    }
    return null;
}

// The first group whose `categories` list one of `item`'s desktop
// categories, or -1.
function categoryGroup(item, groups, apps) {
    if (!groups.some(g => (g.categories ?? []).length > 0))
        return -1;
    const have = item?.categories ?? entryFor(item, apps)?.categories ?? [];
    return groups.findIndex(g => (g.categories ?? []).some(c => have.includes(c)));
}

// Per item, the index of its group in `groups`, or -1 (in no group).
// `placed` ({appKey: groupName}, "" = no group) wins over the config; a
// placement naming a group that no longer exists is ignored. Then every
// group's `items` entries (first), then `categories` through the desktop
// entries `apps`.
function assign(items, groups, placed, apps) {
    return items.map(item => {
        const p = placed?.[appKey(item?.id ?? "")];
        if (p !== undefined) {
            if (p === "")
                return -1;
            const i = groups.findIndex(g => g.name === p);
            if (i >= 0)
                return i;
        }
        const i = groups.findIndex(g => (g.items ?? []).some(e => matches(e, item)));
        return i >= 0 ? i : categoryGroup(item, groups, apps);
    });
}

// `items` in the order of the first entry naming each; items no entry
// names (placed by hand) follow in their own order.
function ordered(items, entries) {
    const rank = item => {
        const i = entries.findIndex(e => matches(e, item));
        return i < 0 ? entries.length : i;
    };
    return items.map((item, k) => ({
                item: item,
                k: k,
                r: rank(item)
            })).sort((a, b) => a.r - b.r || a.k - b.k).map(x => x.item);
}
