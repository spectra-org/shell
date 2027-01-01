.pragma library
.import "trayMatch.js" as Match

// What the tray view shows of tray@1's items, per [bar.tray] (`cfg`).

// {appKey: group} set by hand, while "Move to group" is on.
function placed(cfg, list) {
    const out = {};
    if (cfg?.move_menu === true) {
        for (const p of list ?? [])
            out[p.app] = p.group;
    }
    return out;
}

// [{name, collapsed, items}]; groups with no shown items are left out.
// `arg` (`tray:<arg>`) gives that named group. None gives the unnamed groups
// in config order, then every item in no group, in the tray's order. An item
// sits in one group: the one set by hand ("" = in no group), else the first
// config group with a matching `items` entry (trayMatch.js: exact id, app key
// or glob), else the first group whose `categories` fit the item's. Passive
// items are hidden.
function groupsFor(arg, cfg, items, placedList) {
    const running = items.filter(i => i.status !== "passive");
    const groups = cfg?.groups ?? [];
    const home = Match.assign(running, groups, placed(cfg, placedList), []);
    const make = (g, i) => ({
                name: g.name ?? null,
                collapsed: g.collapsed === true,
                items: Match.ordered(running.filter((_, k) => home[k] === i), g.items ?? [])
            });
    let out;
    if (arg !== "") {
        out = groups.map(make).filter(g => g.name === arg);
    } else {
        out = groups.map(make).filter(g => g.name === null);
        out.push({
            name: null,
            collapsed: cfg?.rest_collapsed === true,
            items: running.filter((_, k) => home[k] === -1)
        });
    }
    return out.filter(g => g.items.length > 0);
}

// The named groups an item can be moved to, in config order.
function targets(cfg) {
    return (cfg?.groups ?? []).map(g => g.name).filter(n => n !== null && n !== undefined && n !== "");
}

// The name of the group `item` is in ("" = none, the rest).
function groupOf(item, cfg, placedList) {
    if (!item)
        return "";
    const groups = cfg?.groups ?? [];
    const i = Match.assign([item], groups, placed(cfg, placedList), [])[0];
    return i >= 0 ? (groups[i].name ?? "") : "";
}
