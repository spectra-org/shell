.pragma library

// privacy@1's derived parts, from the shell's sources (the node) or a fake
// daemon state (the gallery). Pure.

// The groups hidden now: none outside a share.
//   share: state.share_privacy
function hidden(share) {
    return share?.active ? (share.items ?? []).filter(i => i.hidden).map(i => i.name) : [];
}

// The shared workspaces per monitor while sharing.
//   monitors: names; mark: the mark; marksOn(name): {ids, specials, look}
function marks(sharing, monitors, mark, marksOn) {
    return sharing ? monitors.map(m => Object.assign({
            monitor: m,
            mark: mark
        }, marksOn(m))) : [];
}
