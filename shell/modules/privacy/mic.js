.pragma library

// Which input streams count as "an app records the microphone", and the
// names shown for them. Plain data in, so the gallery and tests can feed it.

// A capture of an output (desktop audio, a visualiser) or a level meter
// (pavucontrol's "Peak detect") is not the microphone. A stream counts only
// once its properties are in (milliseconds after it appears, once tracked),
// so such a stream never flashes the chip.
// A stream whose links are all paused only holds the device (an emulator
// opens one at start): `active` false. Without the field (tests, the
// gallery) a stream counts.
function recording(s) {
    const p = s.props ?? {};
    if (Object.keys(p).length === 0 || s.active === false)
        return false;
    if (String(p["stream.capture.sink"]) === "true" || String(p["stream.monitor"]) === "true")
        return false;
    return String(p["media.name"] ?? "") !== "Peak detect";
}

// The app's name: application.name, else the node's description or name.
function appName(s) {
    const p = s.props ?? {};
    return String(p["application.name"] || s.description || s.name || "");
}

// The recording apps' names, without repeats, in stream order.
function apps(streams) {
    const out = [];
    for (const s of streams ?? []) {
        const n = recording(s) ? appName(s) : "";
        if (n !== "" && !out.includes(n))
            out.push(n);
    }
    return out;
}

// "A", "A and B", "A, B and C".
function names(list) {
    const l = list ?? [];
    if (l.length <= 1)
        return l.join("");
    return l.slice(0, -1).join(", ") + " and " + l[l.length - 1];
}

// An id to find the app's icon by (a desktop entry or icon name): the
// portal's app id, the icon name, else the binary. "" when none is given.
function appId(s) {
    const p = s.props ?? {};
    return String(p["pipewire.access.portal.app_id"] || p["application.icon-name"] || p["application.icon_name"] || p["application.process.binary"] || "");
}

// The recording apps' ids by name (the first stream with an id wins).
function appIds(streams) {
    const out = {};
    for (const s of streams ?? []) {
        if (!recording(s))
            continue;
        const n = appName(s), id = appId(s);
        if (n !== "" && id !== "" && !(n in out))
            out[n] = id;
    }
    return out;
}
