.pragma library

// What the workspace pill shows of the slots (Workspaces.slots or a
// gallery's), from [bar.workspaces]: `only` = "active" keeps the active
// slot alone; `windows` = false drops the symbols; `max_windows` caps them
// with a "+N" (`more`), keeping the focused one in. Each slot gets
// `focused`: the index of the focused window's symbol in what is kept, or -1.
function shape(slots, cfg) {
    const c = cfg ?? {};
    const list = c.only === "active" ? slots.filter(s => s.active) : slots;
    return list.map(s => cap(s, c.windows !== false ? (s.symbols ?? []) : [], c.windows !== false ? (s.focused ?? -1) : -1, c.max_windows ?? 0));
}

function cap(slot, symbols, focused, max) {
    let kept = symbols;
    let f = focused;
    if (max > 0 && symbols.length > max) {
        kept = symbols.slice(0, max);
        if (focused >= max) {
            kept[max - 1] = symbols[focused];
            f = max - 1;
        }
    }
    return Object.assign({}, slot, {
        symbols: kept,
        focused: f,
        more: symbols.length - kept.length
    });
}
