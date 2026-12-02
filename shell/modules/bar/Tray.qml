pragma Singleton

import Quickshell
import Quickshell.Services.SystemTray
import QtQuick
import "trayMatch.js" as Match
import "traySpread.js" as Spread

// Groups tray items per the bar's tray config and the groups set by hand
// (TrayPlacement). Data only, no visuals.
Singleton {
    id: root

    // An item's stable app key (trayMatch.js), e.g. "signal" for
    // "Signal_status_icon_1"; what TrayPlacement remembers.
    function keyOf(item): string {
        return Match.appKey(item?.id ?? "");
    }

    // No flatMap: the QML JS engine lacks it.
    // [{name, collapsed, items: [SystemTrayItem]}]; groups with no shown items are left out.
    // `tray:<name>` gives that named group. `tray` gives the unnamed groups in
    // config order, then every item in no group, in SystemTray order.
    // An item sits in one group: the one set by hand (TrayPlacement; "" = in
    // no group), else the first config group with a matching `items` entry
    // (trayMatch.js: exact id, app key or glob), else the first group whose
    // `categories` fit the item's desktop file. Passive items (SNI status
    // Passive) are hidden.
    // `items`: the tray items to group (default: the live SystemTray items),
    // e.g. fakes in the gallery. `placed`: {appKey: group} (default:
    // TrayPlacement while `move_menu` is on, else none: set aside).
    function groupsFor(entry, trayCfg, items, placed, apps) {
        const running = (items ?? SystemTray.items.values).filter(item => item.status !== Status.Passive);
        const groups = trayCfg?.groups ?? [];
        const home = Match.assign(running, groups, placed ?? placedFor(trayCfg), appsFor(groups, apps));
        const make = (g, i) => ({
                    name: g.name ?? null,
                    collapsed: g.collapsed === true,
                    items: Match.ordered(running.filter((_, k) => home[k] === i), g.items ?? [])
                });
        let out;
        if (entry.startsWith("tray:")) {
            const name = entry.slice("tray:".length);
            out = groups.map(make).filter(g => g.name === name);
        } else {
            out = groups.map(make).filter(g => g.name === null);
            out.push({
                name: null,
                collapsed: trayCfg?.rest_collapsed === true,
                items: running.filter((_, k) => home[k] === -1)
            });
        }
        return out.filter(g => g.items.length > 0);
    }

    // The desktop entries as plain objects for trayMatch.js, read only
    // when a group has `categories` (the list loads in the background, so
    // groups fill once it is there). `given`: fakes (gallery, tests).
    function appsFor(groups, given): var {
        if (given !== undefined)
            return given;
        if (!groups.some(g => (g.categories ?? []).length > 0))
            return [];
        return DesktopEntries.applications.values.map(e => ({
                    id: e.id,
                    name: e.name,
                    startupClass: e.startupClass,
                    command: e.command,
                    categories: e.categories
                }));
    }

    // Tint "spread": which of `n` colours `item` gets (traySpread.js), over
    // every tray item (`items`; default: a gallery fake's `fakeTray`, else
    // the live ones), so the bar and the item's menu agree.
    function spreadSlot(item, n, items): int {
        const keys = (items ?? item?.fakeTray ?? SystemTray.items.values).map(i => keyOf(i));
        return Spread.slots(keys, n)[keyOf(item)] ?? 0;
    }

    // The groups set by hand, while "Move to group" is on.
    function placedFor(trayCfg): var {
        return trayCfg?.move_menu === true ? TrayPlacement.placed : ({});
    }

    // The named groups an item can be moved to, in config order.
    function targets(trayCfg): var {
        return (trayCfg?.groups ?? []).map(g => g.name).filter(n => n !== null && n !== undefined && n !== "");
    }

    // The name of the group `item` is in ("" = none, the rest).
    function groupOf(item, trayCfg): string {
        const groups = trayCfg?.groups ?? [];
        const i = Match.assign([item], groups, placedFor(trayCfg), appsFor(groups))[0];
        return i >= 0 ? (groups[i].name ?? "") : "";
    }
}
