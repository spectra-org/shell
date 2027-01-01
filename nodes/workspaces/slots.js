.pragma library

// What one monitor's bar shows of a workspaces@1 state: the slots, the
// special workspaces and their glyphs, shaped by [bar.workspaces]. Pure,
// so the gallery and the probes use it (tools/displays-test).

// A workspace's glyphs, in window order, and the focused one's index or -1.
function glyphs(ws) {
    return (ws?.windows ?? []).map(w => w.icon);
}
function focusedIndex(ws) {
    return (ws?.windows ?? []).findIndex(w => w.focused);
}
function occupied(ws) {
    return (ws?.windows ?? []).length > 0;
}

// [{id, label, active, occupied, symbols: [string], focused: index or -1}]
//   shown:      how many slots at least (cfg.shown, default 5)
//   perMonitor: 0: the monitor's existing workspaces; N > 0: the block of
//               N ids around its active workspace (1..N, N+1..2N, ...)
function slots(state, monitorName, shown, perMonitor) {
    const monitor = (state?.monitors ?? []).find(m => m.name === monitorName) ?? null;
    const activeId = Math.max(0, monitor?.active ?? 0);
    const regular = (state?.workspaces ?? []).filter(w => w.id > 0 && !w.special);
    const slot = (id, label, ws) => ({
                id: id,
                label: label,
                active: id === activeId,
                occupied: occupied(ws),
                symbols: glyphs(ws),
                focused: focusedIndex(ws)
            });
    if (perMonitor > 0) {
        // A block slot whose workspace sits on another monitor is left out:
        // plain Hyprland numbers workspaces across all monitors.
        const elsewhere = ws => !!ws?.monitor && ws.monitor !== monitorName;
        const base = activeId > 0 ? Math.floor((activeId - 1) / perMonitor) * perMonitor : 0;
        const byId = new Map(regular.filter(w => w.id > base && w.id <= base + perMonitor).map(w => [w.id, w]));
        let highest = activeId > 0 ? activeId - base : 0;
        for (const [id, ws] of byId) {
            if (occupied(ws) && !elsewhere(ws))
                highest = Math.max(highest, id - base);
        }
        const n = Math.min(perMonitor, Math.max(shown, highest));
        const out = [];
        for (let i = 1; i <= n; i++) {
            const ws = byId.get(base + i) ?? null;
            if (!elsewhere(ws))
                out.push(slot(base + i, String(i), ws));
        }
        return out;
    }
    return regular.filter(w => w.monitor === monitorName).sort((a, b) => a.id - b.id).map(w => slot(w.id, w.name, w));
}

// The open special workspace on the monitor (bare name), or "".
function openSpecial(state, monitorName) {
    return (state?.monitors ?? []).find(m => m.name === monitorName)?.special ?? "";
}

function bare(name) {
    return String(name ?? "").replace(/^special:/, "");
}

// [{name, symbols: [string]}]: every special workspace by bare name, the
// open one too while the compositor has not listed it yet. By name:
// Hyprland gives specials no id.
function specials(state, open) {
    const byName = new Map();
    for (const w of state?.workspaces ?? []) {
        if (w.special || String(w.name ?? "").startsWith("special:"))
            byName.set(bare(w.name), w);
    }
    if (open !== "" && !byName.has(open))
        byName.set(open, null);
    return [...byName.keys()].sort().map(n => ({
                name: n,
                symbols: glyphs(byName.get(n))
            }));
}

// Built-in glyphs per bare special workspace name (like Caelestia's).
const builtinIcons = {
    special: "star",
    magic: "auto_awesome",
    communication: "forum",
    chat: "forum",
    music: "music_note",
    todo: "checklist",
    sysmon: "monitor_heart"
};

// {icon, letter}: the configured glyph, else a built-in one, else (icon
// "") the name's first letter in upper case.
function glyph(name, icons) {
    const own = (map, key) => map && Object.prototype.hasOwnProperty.call(map, key) ? String(map[key]) : "";
    const icon = own(icons, name) || own(builtinIcons, name);
    return {
        icon: icon,
        letter: icon === "" ? String(name ?? "").charAt(0).toUpperCase() : ""
    };
}

// What the pill shows of the slots, from [bar.workspaces]: `only` =
// "active" keeps the active slot alone; `windows` = false drops the
// symbols; `max_windows` caps them with a "+N" (`more`), keeping the
// focused one in. Each slot's `focused` indexes what is kept, or -1.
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

// The wheel: one step per notch (120 eighths of a degree); touchpads add
// up. Returns {steps, rest}.
function wheel(acc, delta) {
    const sum = acc + delta;
    const steps = sum > 0 ? Math.floor(sum / 120) : Math.ceil(sum / 120);
    return {
        steps: steps,
        rest: sum - steps * 120
    };
}
