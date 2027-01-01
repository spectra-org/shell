.pragma library

// workspaces@1 states for the pages that draw the workspaces view itself.
//   windows:  {id: [glyph]} the regular workspaces' windows on DP-1
//   active:   the id DP-1 shows
//   focused:  {id: index} the focused window's index there
//   specials: [{name, symbols}] the special workspaces
//   open:     the special workspace open on DP-1 ("" none)
function state(windows, active, focused, specials, open) {
    const win = (icons, f) => icons.map((icon, i) => ({
                    app: icon,
                    icon: icon,
                    focused: i === f
                }));
    const ws = Object.keys(windows).map(id => ({
                id: Number(id),
                name: String(id),
                monitor: "DP-1",
                special: false,
                urgent: false,
                windows: win(windows[id], (focused ?? {})[id] ?? -1)
            }));
    for (const s of specials ?? [])
        ws.push({
            id: -99,
            name: "special:" + s.name,
            monitor: "",
            special: true,
            urgent: false,
            windows: win(s.symbols ?? [], -1)
        });
    return {
        monitors: [
            {
                name: "DP-1",
                active: active,
                special: open ?? "",
                focused: true
            }
        ],
        workspaces: ws
    };
}
