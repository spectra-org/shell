.pragma library

// The audio node's pure parts (no PipeWire): a device's form, the outputs
// the bar shows and switches between, and the bar item (indicator@1) from
// audio@1's state and the [bar.audio] settings. The gallery uses them too.

// A device's form from its own hints: "headphones" | "speaker" | "tv". The
// form factor, else a telling icon name (not the generic "audio-card"),
// else its description and name; else a speaker.
function formOf(name, description, props) {
    const ff = String(props["device.form-factor"] ?? "").toLowerCase();
    if (["headphone", "headset", "hands-free", "handset"].includes(ff))
        return "headphones";
    if (ff === "tv")
        return "tv";
    if (["speaker", "internal", "computer", "hifi", "portable", "car"].includes(ff))
        return "speaker";
    for (const key of ["device.icon-name", "device.icon_name", "node.icon-name"]) {
        const icon = String(props[key] ?? "").toLowerCase();
        if (/headphone|headset/.test(icon))
            return "headphones";
        if (/video-display|\btv\b|hdmi/.test(icon))
            return "tv";
        if (/speaker/.test(icon))
            return "speaker";
    }
    const text = (description + " " + name).toLowerCase();
    if (/headphone|headset|earbud|buds/.test(text))
        return "headphones";
    if (/hdmi|displayport/.test(text))
        return "tv";
    return "speaker";
}

// A device's form with the `icons` setting (node name -> form) first.
function form(device, icons) {
    const set = (icons ?? {})[device?.name ?? ""];
    if (set === "headphones" || set === "speaker" || set === "tv")
        return set;
    return device?.form ?? "speaker";
}

function glyph(kind, crossed) {
    if (kind === "headphones")
        return crossed ? "headset_off" : "headphones";
    if (kind === "tv")
        return crossed ? "tv_off" : "tv";
    return crossed ? "volume_off" : "speaker";
}

// The devices shown: all but the skipped ones; the default stays.
function shown(devices, defaultId, skip) {
    return (devices ?? []).filter(d => d.id === defaultId || !(skip ?? []).includes(d.name));
}

// The output a switch goes to: the next after the default in the server's
// order (dir -1: the previous one), wrapping, leaving out `skip`; null:
// nothing to switch to.
function nextTarget(devices, defaultId, skip, dir) {
    const step = dir < 0 ? -1 : 1;
    const n = devices.length;
    const at = devices.findIndex(d => d.id === defaultId);
    const start = at >= 0 ? at : (step > 0 ? -1 : n);
    for (let i = 1; i <= n; i++) {
        const d = devices[((start + step * i) % n + n) % n];
        if (d.id !== defaultId && !(skip ?? []).includes(d.name))
            return d;
    }
    return null;
}

// The bar's audio item. Muted: the crossed symbol, urgent; no ready
// output: no_sound. `levelIcon`: the speaker by volume (the volume look).
function item(state, settings) {
    const s = settings ?? {};
    const out = state?.output ?? {};
    const ready = out.ready ?? false;
    const muted = ready && (out.muted ?? false);
    const volume = ready ? (out.volume ?? 0) : 0;
    const def = state?.defaultSink ?? -1;
    const list = shown(state?.sinks, def, s.skip);
    const active = list.find(d => d.id === def) ?? null;
    const kind = active ? form(active, s.icons) : "speaker";
    const percent = Math.round(volume * 100);
    const name = active?.label ? "Audio output " + active.label : "Audio output";
    return {
        id: "audio",
        icon: ready ? glyph(kind, muted) : "no_sound",
        outline: ready && kind === "tv",
        label: ready ? String(percent) : "--",
        tooltip: ready ? name + (muted ? ", muted" : ", volume " + percent + "%") : "No audio",
        badge: "",
        tone: !ready ? "normal" : muted ? "urgent" : "active",
        busy: false,
        level: Math.min(1, volume),
        levelIcon: !ready ? "no_sound" : muted ? "volume_off" : percent === 0 ? "volume_mute" : volume < 0.5 ? "volume_down" : "volume_up",
        choices: ready ? list.map(d => {
            const k = form(d, s.icons);
            return {
                id: String(d.id),
                icon: glyph(k, d.id === def && muted),
                outline: k === "tv",
                label: d.label,
                active: d.id === def
            };
        }) : [],
        popout: "audio-popout",
        actions: {
            primary: "next-output",
            secondary: "mute",
            scroll: "volume"
        }
    };
}
