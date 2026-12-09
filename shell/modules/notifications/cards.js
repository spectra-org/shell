.pragma library
.import "historyRows.js" as Rows

// App groups for the mouse-first history looks (cards, caelestia, stacks):
// one group per app (or per app and website for a split browser), in order
// of each group's newest entry. Pure: no Quickshell, no QML types.
//
//   group: {key, app, site (the website's image for a split browser group,
//           else ""), n (its newest entry), count, items (newest first),
//           critical (an entry in it is critical)}
//   split(n): split this entry's app by image (Notifications.splits)

function _grouped(history, split, keep) {
    const byKey = {};
    const groups = [];
    for (const n of history) {
        if (!keep(n))
            continue;
        const k = Rows.groupKey(n, split);
        let g = byKey[k];
        if (!g) {
            g = {
                key: k,
                app: n.app,
                site: k !== n.app ? n.image : "",
                n: n,
                count: 0,
                items: [],
                critical: false
            };
            byKey[k] = g;
            groups.push(g);
        }
        g.items.push(n);
        g.count++;
        g.critical = g.critical || Rows.isCritical(n);
    }
    return groups;
}

// cards and stacks: critical entries apart (on top, as the critical card), the
// rest as groups. Critical entries are not repeated inside their app's group.
// cards(history, split) -> {critical: [n], groups: [group]}
function cards(history, split) {
    return {
        critical: history.filter(n => Rows.isCritical(n)),
        groups: _grouped(history, split, n => !Rows.isCritical(n))
    };
}

// caelestia: every entry in its app's group, groups with a critical entry first
// (Caelestia keeps critical inside the group: a red disc and pill).
function groups(history, split) {
    const all = _grouped(history, split, () => true);
    return all.filter(g => g.critical).concat(all.filter(g => !g.critical));
}

// Whether a group is open: what the user set (`opened`, {key: bool}), else
// the newest `openFirst` groups.
function isOpen(opened, key, index, openFirst) {
    const v = opened[key];
    return v === undefined ? index < openFirst : v === true;
}

// The ids of every entry of a group (its Clear button).
function ids(group) {
    return group.items.map(n => n.id);
}

// A notification's actions for buttons: "Open" first (the default action,
// or, with `openable`, the app's window even without one), then the
// others as sent. With `reply` (inline replies on), KDE's "inline-reply"
// comes right after Open.
function actions(n, openable, reply) {
    const all = n.actions ?? [];
    const a = reply === true ? all.filter(x => x.key === "inline-reply").concat(all.filter(x => x.key !== "inline-reply")) : all;
    const open = a.some(x => x.key === "default") || openable === true ? [
        {
            key: "default",
            label: "Open"
        }
    ] : [];
    return open.concat(a.filter(x => x.key !== "default"));
}

// Whether a loaded image is a picture to show large (a screenshot, a photo)
// rather than an avatar or an icon: wider or taller than square by a
// quarter, or square but large. Avatars come square and small.
function isPicture(w, h) {
    if (w <= 0 || h <= 0)
        return false;
    const r = w / h;
    return r > 1.25 || r < 0.8;
}

// A copy of a {key: value} map with `key` set to `on` (open/closed state).
function set(map, key, on) {
    const e = Object.assign({}, map);
    e[key] = on;
    return e;
}
