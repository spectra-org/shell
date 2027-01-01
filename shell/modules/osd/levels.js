.pragma library

// The OSD slot over level@1's state ({<node>: {levels}}): an entry `x` takes
// the levels `x` and `x:<arg>` (`brightness:DP-1`).

function all(state) {
    const out = [];
    for (const node of Object.keys(state ?? {}))
        for (const l of state[node]?.levels ?? [])
            out.push(Object.assign({
                node: node
            }, l));
    return out;
}

function fits(entry, id) {
    return id === entry || id.startsWith(entry + ":");
}

// The level an entry shows on `screen`: one bound to no screen, else the one
// last shown, else this screen's; null for none.
function pick(state, entry, shown, screen) {
    const c = all(state).filter(l => fits(entry, l.id));
    return c.find(l => !l.monitor) ?? c.find(l => l.id === shown) ?? c.find(l => l.monitor === screen) ?? null;
}

// The entries with something to show, in order. `shown`: entry -> level id.
function rows(state, entries, shown, screen) {
    return (entries ?? []).filter(e => pick(state, e, shown[e], screen) !== null);
}

// How many screens an entry has levels for.
function screens(state, entry) {
    return all(state).filter(l => l.monitor && fits(entry, l.id)).length;
}
