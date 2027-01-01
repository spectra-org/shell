.pragma library

// A key per tray item, for commands and popouts: its id, numbered (`#2` …)
// when items share one. Used by the node and by the menu view, which finds the
// item in the same qs.
function keys(items) {
    const seen = {};
    return items.map(i => {
        const id = i?.id ?? "";
        seen[id] = (seen[id] ?? 0) + 1;
        return seen[id] === 1 ? id : id + "#" + seen[id];
    });
}

// The item with `key`, or null.
function find(items, key) {
    const i = keys(items).indexOf(key);
    return i < 0 ? null : items[i];
}
