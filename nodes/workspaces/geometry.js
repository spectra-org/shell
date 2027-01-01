.pragma library

// Where the slots sit in the pill, in the slot area's coordinates. Pure.

// One {top, height} per slot: a slot and its symbol rows (none merged).
//   size: {slot, row, gap} (Look.barWsSlot, barWsRow, barWsGap)
function layout(slots, merged, size) {
    const out = [];
    let y = 0;
    for (const s of slots) {
        const rows = merged ? 0 : (s.symbols ?? []).length + (s.more > 0 ? 1 : 0);
        const h = size.slot + rows * size.row;
        out.push({
            top: y,
            height: h
        });
        y += h + size.gap;
    }
    return out;
}

// Merged looks: [{top, height}] for each run of workspaces with windows.
function runs(slots, layout) {
    const out = [];
    let start = -1;
    for (let i = 0; i <= slots.length; i++) {
        const used = i < slots.length && slots[i].occupied;
        if (used && start < 0)
            start = i;
        if (!used && start >= 0) {
            const end = layout[i - 1];
            out.push({
                top: layout[start].top,
                height: end.top + end.height - layout[start].top
            });
            start = -1;
        }
    }
    return out;
}
