.pragma library

// The share picker's Workspaces and Windows sections as columns (138, SPM2):
// one column per monitor, left to right as arranged, as wide as the monitor
// is; what sits on a special workspace or on no listed monitor in a row
// below. Pure; tests in tools/share-picker-test.

// A workspace named special:*, or a window on one (`special`).
function isSpecial(item) {
    return item.special === true || (item.name ?? "").startsWith("special:");
}

// A window's monitor: its workspace's, else the one Hyprland's window info
// names by id (`monitors` [{id, name}]); "" = unknown.
function windowMonitor(wsMonitor, monitorId, monitors) {
    if (wsMonitor)
        return wsMonitor;
    return (monitors ?? []).find(m => m.id === monitorId)?.name ?? "";
}

// outputs [{name, x, y, w, h}], items (workspaces or windows) [{monitor,
// name or special}] -> {columns: [{name, w, h, items}], extra, extraTitle};
// items and extra are indices into `items`, in its order. Columns go by x
// only (an offset monitor keeps its place in the row; y doesn't matter in
// one row).
function columns(outputs, items) {
    const order = (outputs ?? []).map((o, i) => [o, i]).sort((a, b) => (a[0].x - b[0].x) || (a[1] - b[1])).map(p => p[0]);
    const cols = order.map(o => ({
                name: o.name,
                w: o.w,
                h: o.h,
                items: []
            }));
    const extra = [];
    let other = false;
    (items ?? []).forEach((ws, i) => {
        const col = isSpecial(ws) ? null : cols.find(c => c.name === ws.monitor);
        if (col) {
            col.items.push(i);
            return;
        }
        extra.push(i);
        other = other || !isSpecial(ws);
    });
    return {
        columns: cols,
        extra: extra,
        extraTitle: other ? "Other" : "Special"
    };
}

// Column widths for `total` px with `gap` px between: in proportion to the
// monitors' logical widths (`sizes`), at least `min` each. When even the
// minimum doesn't fit, every column gets it and the row is wider than
// `total` (it scrolls sideways).
function widths(sizes, total, gap, min) {
    const n = sizes.length;
    if (n === 0)
        return [];
    const fixed = sizes.map(() => false);
    for (; ; ) {
        const free = sizes.filter((s, i) => !fixed[i]);
        const avail = total - gap * (n - 1) - min * (n - free.length);
        const sum = free.reduce((a, b) => a + b, 0);
        if (free.length === 0 || avail <= 0 || sum <= 0)
            return sizes.map(() => min);
        const out = sizes.map((s, i) => fixed[i] ? min : avail * s / sum);
        const short = out.map((w, i) => !fixed[i] && w < min);
        if (!short.some(x => x))
            return out;
        short.forEach((s, i) => {
            if (s)
                fixed[i] = true;
        });
    }
}

// A thumbnail `width` px wide in the shape of a w x h monitor.
function thumbHeight(width, w, h) {
    return w > 0 && h > 0 ? width * h / w : 0;
}

// Where `index` is: {col, row}; col -1 is the row below; null when absent.
function find(layout, index) {
    for (let c = 0; c < layout.columns.length; c++) {
        const r = layout.columns[c].items.indexOf(index);
        if (r >= 0)
            return {
                col: c,
                row: r
            };
    }
    const r = layout.extra.indexOf(index);
    return r >= 0 ? {
        col: -1,
        row: r
    } : null;
}

// The first item: the top of the first column with any, else below.
function first(layout) {
    const c = layout.columns.find(c => c.items.length > 0);
    return c ? c.items[0] : (layout.extra[0] ?? -1);
}

// The item an arrow key ("left", "right", "up", "down") moves to:
// up and down within a column (down from its last goes below), left and
// right to the nearest column with items at the same row (or its
// last), in the row below left and right along it, up back to a column.
function step(layout, index, key) {
    const at = find(layout, index);
    if (!at)
        return first(layout);
    const cols = layout.columns;
    if (at.col < 0) {
        const ex = layout.extra;
        if (key === "left")
            return ex[Math.max(0, at.row - 1)];
        if (key === "right")
            return ex[Math.min(ex.length - 1, at.row + 1)];
        if (key === "up") {
            const filled = cols.filter(c => c.items.length > 0);
            const c = filled[Math.min(at.row, filled.length - 1)];
            return c ? c.items[c.items.length - 1] : index;
        }
        return index;
    }
    const items = cols[at.col].items;
    switch (key) {
    case "up":
        return items[Math.max(0, at.row - 1)];
    case "down":
        if (at.row + 1 < items.length)
            return items[at.row + 1];
        return layout.extra.length > 0 ? layout.extra[0] : index;
    case "left":
    case "right":
        for (let c = at.col + (key === "left" ? -1 : 1); c >= 0 && c < cols.length; c += key === "left" ? -1 : 1) {
            const it = cols[c].items;
            if (it.length > 0)
                return it[Math.min(at.row, it.length - 1)];
        }
        return index;
    }
    return index;
}

// Where the section starts: the first item shown on monitor `focused`, else
// the first.
function start(layout, items, focused) {
    const i = (items ?? []).findIndex(w => focused !== "" && w.shownOn === focused && !isSpecial(w));
    return i >= 0 ? i : first(layout);
}

// The scroll position that shows the span [start, start + size] in a view
// `view` px long over `content` px, moving as little as possible from `pos`
// and never past either end.
function reveal(pos, start, size, view, content) {
    let p = pos;
    if (start < p)
        p = start;
    else if (start + size > p + view)
        p = start + size - view;
    return Math.max(0, Math.min(p, Math.max(0, content - view)));
}
