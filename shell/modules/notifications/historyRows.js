.pragma library

// Notification history looks (timeline, filters): the rows each look lists,
// from the history (newest first). Pure: no Quickshell, no QML types.
//
// A row: {kind, key, n?, ...}
//   "critical": a critical entry, drawn as the critical popup card
//               (filters: pinned, kept on top)
//   "row":      a compact entry (timeline, filters)
//   "section":  a heading (timeline): title
// `key` is unique and stays the same across history refreshes.

function isCritical(n) {
    return n.urgency === "critical";
}

function entryRow(kind, n) {
    return {
        kind: kind,
        key: "n:" + n.id,
        n: n
    };
}

// The group of an entry: its app, and for a split app (browsers) its
// image too (images are stored under a content hash: one website = one file).
function groupKey(n, split) {
    return split(n) && (n.image ?? "") !== "" ? n.app + "\n" + n.image : n.app;
}

// 0 today, 1 yesterday, 2 older, by local date. time: unix seconds;
// dayStart: local midnight today in ms.
function day(time, dayStart) {
    const ms = time * 1000;
    if (ms >= dayStart)
        return 0;
    const d = new Date(dayStart);
    const yesterday = new Date(d.getFullYear(), d.getMonth(), d.getDate() - 1).getTime();
    return ms >= yesterday ? 1 : 2;
}

// Case-insensitive match in title, body or app.
function matches(n, query) {
    const q = query.trim().toLowerCase();
    if (q === "")
        return true;
    return [n.summary, n.body, n.app].some(s => (s ?? "").toLowerCase().includes(q));
}

var DAYS = ["Today", "Yesterday", "Older"];

// Newest first under Today / Yesterday / Older, filtered by `query`. A
// section never repeats (an entry older than the one above stays in the
// earlier section).
function timeline(history, query, dayStart) {
    const rows = [];
    let last = -1;
    for (const n of history) {
        if (!matches(n, query))
            continue;
        const d = Math.max(last, day(n.time, dayStart));
        if (d !== last) {
            rows.push({
                kind: "section",
                key: "s:" + d,
                title: DAYS[d]
            });
            last = d;
        }
        rows.push(entryRow(isCritical(n) ? "critical" : "row", n));
    }
    return rows;
}

// The filter chips: [{app, count}] in order of each app's newest entry.
function apps(history) {
    const counts = {};
    const order = [];
    for (const n of history) {
        if (counts[n.app] === undefined) {
            counts[n.app] = 0;
            order.push(n.app);
        }
        counts[n.app]++;
    }
    return order.map(a => ({
                app: a,
                count: counts[a]
            }));
}

// Critical entries pinned on top (under every filter), then the entries of
// `app` ("" = all).
function filters(history, app) {
    const rows = [];
    for (const n of history) {
        if (isCritical(n)) {
            const r = entryRow("critical", n);
            r.pinned = true;
            rows.push(r);
        }
    }
    for (const n of history) {
        if (!isCritical(n) && (app === "" || n.app === app))
            rows.push(entryRow("row", n));
    }
    return rows;
}

// Whether the keyboard can stop on a row; `shown(row)` says if the view
// shows it.
function selectable(row, shown) {
    return row.kind !== "section" && shown(row);
}

// The next selectable index from `from` in `dir` (+1/-1); `from` itself if
// none. from -1 with dir +1 finds the first.
function step(rows, from, dir, shown) {
    for (let i = from + dir; i >= 0 && i < rows.length; i += dir) {
        if (selectable(rows[i], shown))
            return i;
    }
    return from;
}

// The index of `key`, else the selectable row nearest to `index`; -1 for
// none.
function find(rows, key, index, shown) {
    const i = rows.findIndex(r => r.key === key);
    if (i >= 0 && selectable(rows[i], shown))
        return i;
    const at = Math.max(0, Math.min(index, rows.length - 1));
    for (let d = 0; d < rows.length; d++) {
        for (const j of [at + d, at - d]) {
            if (j >= 0 && j < rows.length && selectable(rows[j], shown))
                return j;
        }
    }
    return -1;
}
