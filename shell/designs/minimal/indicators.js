.pragma library

// indicator@1's state is {<node>: {items}}: the item a bar entry names, with
// its provider as `node`; null when no provider publishes it.
function find(state, id) {
    for (const node in state ?? {}) {
        const it = (state[node]?.items ?? []).find(i => i.id === id);
        if (it)
            return Object.assign({
                node: node
            }, it);
    }
    return null;
}
