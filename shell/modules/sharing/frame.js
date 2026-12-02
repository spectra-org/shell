.pragma library

// Where the share frame goes on one monitor. Pure; tests in
// tools/share-test. Monitor-local logical px.
//   cfg:   state.sharing_indicator ({frame, frame_monitors})
//   share: state.sharing ({full, regions, workspaces, windows}): whole
//          monitors, monitors with a region (box unknown), workspace names,
//          window addresses
//   mon:   {name, id, x, y, w, h, reserved: [l, t, r, b], active, special}
//          (active/special: workspace names; special "" when none is open)
//   wins:  [{address, monitor (id), workspace (name), hidden, fullscreen,
//          at: [x, y], size: [w, h]}] (Hyprland clients)
//   gap:   space between the border and the frame (0: on it)
//   line:  the frame's width
// Returns [{x, y, w, h, dashed, radius, power}]:
//   - a whole monitor or the workspace on top there: the usable area
//     (radius null: the bar fillets')
//   - a region: the usable area, dashed (Hyprland doesn't say where)
//   - a window: round the window's border while its workspace is on top
//     there, on its border, its corners the window's grown by it,
//     with the window's rounding power (share.window_looks,
//     else Hyprland's defaults: rounding 0, power 2, border 1)
//   - frame_monitors "all": the usable area of every monitor
function frames(cfg, share, mon, wins, gap, line) {
    if (!(cfg?.frame ?? true))
        return [];
    const usable = area(mon);
    if ((cfg?.frame_monitors ?? "shared") === "all")
        return [usable];
    const top = mon.special || mon.active || "";
    if (has(share?.full, mon.name) || (top !== "" && has(share?.workspaces, top)))
        return [usable];
    const out = [];
    if (has(share?.regions, mon.name))
        out.push(Object.assign({}, usable, {
            dashed: true
        }));
    const shared = (share?.windows ?? []).map(norm);
    for (const w of wins ?? []) {
        if (shared.indexOf(norm(w.address)) < 0 || w.hidden || w.monitor !== mon.id)
            continue;
        if (top === "" || w.workspace !== top || !w.at || !w.size)
            continue;
        out.push(around(w, mon, lookOf(share, w), gap, line));
    }
    return out;
}

// A window's look by address; a fullscreen window has no corners or border.
function lookOf(share, w) {
    if ((w.fullscreen ?? 0) > 0)
        return {
            rounding: 0,
            power: 2,
            border: 0
        };
    const looks = share?.window_looks ?? {};
    for (const a in looks) {
        if (norm(a) === norm(w.address))
            return looks[a];
    }
    return {
        rounding: 0,
        power: 2,
        border: 1
    };
}

// The frame lies ON Hyprland's border, from the window's edge outwards, as
// wide as the border or the frame line, whichever is wider (no gap); its
// outer corner the window's rounding grown by that width.
function around(w, mon, look, gap, line) {
    const e = Math.max(look.border, line) + gap;
    return {
        x: w.at[0] - mon.x - e,
        y: w.at[1] - mon.y - e,
        w: w.size[0] + 2 * e,
        h: w.size[1] + 2 * e,
        dashed: false,
        radius: look.rounding > 0 ? look.rounding + e : 0,
        power: look.power,
        line: Math.max(look.border, line)
    };
}

function area(mon) {
    const r = mon.reserved ?? [0, 0, 0, 0];
    return {
        x: r[0],
        y: r[1],
        w: mon.w - r[0] - r[2],
        h: mon.h - r[1] - r[3],
        dashed: false
    };
}

function has(list, name) {
    return (list ?? []).indexOf(name) >= 0;
}

// "0x55aa" and "55aa" are the same window.
function norm(a) {
    return String(a ?? "").toLowerCase().replace(/^0x/, "");
}
