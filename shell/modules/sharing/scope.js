.pragma library

// Which monitors show the share indicator. Pure; tests in
// tools/share-test.
//   cfg:       state.sharing_indicator ({look, monitors, frame, frame_monitors})
//   share:     {monitors: [names], comms: name | null, screens: [names]}
//              (the shared monitors, the comms role, the connected screens)
//   name:      the monitor asked about

// The chip/tab/bar look on `name`: "" for none.
function lookOn(cfg, share, name) {
    const look = cfg?.look ?? "chip";
    if (look === "none")
        return "";
    return scopeHas(cfg?.monitors ?? "all", share, name) ? look : "";
}

// A scope or a list. A share is never shown nowhere: a scope or list
// that matches no connected screen falls back to every monitor.
function scopeHas(monitors, share, name) {
    const screens = share.screens ?? [];
    if (Array.isArray(monitors))
        return anyOn(monitors, screens) ? monitors.indexOf(name) >= 0 : true;
    if (monitors === "shared") {
        const shared = share.monitors ?? [];
        return anyOn(shared, screens) ? shared.indexOf(name) >= 0 : true;
    }
    if (monitors === "comms") {
        const c = share.comms ?? null;
        return c !== null && screens.indexOf(c) >= 0 ? name === c : true;
    }
    return true;
}

function anyOn(names, screens) {
    return names.some(n => screens.indexOf(n) >= 0);
}

// The card's lines: what is shared, one line each: whole
// monitors, regions ("DP-1, a region"), workspaces, windows (never a title,
// 009); none while the mode is on without share data.
//   share: state.sharing ({monitors, window, full, regions, workspaces, windows})
function lines(share) {
    const s = share ?? {};
    const full = s.full ?? [];
    const regions = s.regions ?? [];
    // An older daemon sends `monitors` only: those as whole monitors.
    const whole = full.length + regions.length === 0 ? (s.monitors ?? []) : full;
    const out = whole.map(m => ({
                icon: "monitor",
                text: m
            }));
    for (const m of regions)
        out.push({
            icon: "crop_free",
            text: m + ", a region"
        });
    for (const w of s.workspaces ?? [])
        out.push({
            icon: "workspaces",
            text: w.startsWith("special:") ? "Special workspace " + w.slice(8) : "Workspace " + w
        });
    const n = (s.windows ?? []).length;
    if (n > 1)
        out.push({
            icon: "select_window",
            text: n + " windows"
        });
    else if (n === 1 || s.window)
        out.push({
            icon: "select_window",
            text: "A window"
        });
    return out;
}

// The shared workspaces on one monitor's bar: Hyprland's
// workspaces whose name is shared and that live on `monitor`, as slot ids
// (regular) and special names (without "special:"). A bar never marks a
// workspace by its position or label (the same label "1" is on every bar).
//   shared:     state.sharing.workspaces (names)
//   workspaces: [{id, name, monitor}] (Hyprland's)
function marks(shared, workspaces, monitor) {
    const out = {
        ids: [],
        specials: []
    };
    for (const w of workspaces ?? []) {
        if ((shared ?? []).indexOf(w.name) < 0 || w.monitor !== monitor)
            continue;
        if (String(w.name).startsWith("special:"))
            out.specials.push(String(w.name).slice(8));
        else
            out.ids.push(w.id);
    }
    return out;
}
