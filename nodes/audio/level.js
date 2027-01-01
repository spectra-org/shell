.pragma library

// The audio node's level@1 (pure): the default output and input from
// audio@1's state, and which of them the user changed.

function level(id, icon, crossed, tone, d) {
    return {
        id: id,
        icon: d.muted ? crossed : icon,
        value: d.volume,
        off: d.muted,
        toggles: true,
        label: "",
        monitor: null,
        steps: null,
        tone: tone
    };
}

// The ready ones only.
function levels(state) {
    const out = [];
    if (state?.output?.ready)
        out.push(level("volume", "volume_up", "volume_off", "primary", state.output));
    if (state?.input?.ready)
        out.push(level("mic", "mic", "mic_off", "tertiary", state.input));
    return out;
}

// How long a device that appears or becomes the default stays quiet.
const QUIET_MS = 1000;

// {seen, changed}: what is there now and the ids that changed since `seen`
// (the last result's; {} at first).
function changes(seen, state, now) {
    const next = {};
    const changed = [];
    const devices = {
        volume: state?.defaultSink,
        mic: state?.defaultSource
    };
    for (const l of levels(state)) {
        const last = seen[l.id];
        const same = last !== undefined && last.device === devices[l.id];
        const quiet = same ? last.quiet : now + QUIET_MS;
        next[l.id] = {
            device: devices[l.id],
            value: l.value,
            off: l.off,
            quiet: quiet
        };
        if (same && (last.value !== l.value || last.off !== l.off) && now >= quiet)
            changed.push(l.id);
    }
    return {
        seen: next,
        changed: changed
    };
}
