.pragma library

// The Displays page's draft (182): plain functions over the daemon's
// settings ({output, enabled, mode {width, height, refresh}, x, y, scale,
// transform, mirror, vrr, ten_bit}).
//   edit(draft, conn, field, value): a copy with one field changed
//   changes(draft, outputs): how many fields differ from what runs
//   logical(s): [w, h] on the desktop (rotated, scaled)
//   modes(output): the sizes, biggest first; rates(output, w, h): refreshes
//   nearest(rates, hz): the listed rate within 0.5 Hz of hz, else hz (Hyprland
//   reads the running rate with more decimals than its mode list)
//   options(outputs): the picker's tiles

const FIELDS = ["enabled", "x", "y", "scale", "transform", "mirror", "vrr", "ten_bit"];

function edit(draft, conn, field, value) {
    return draft.map(s => {
        if (s.output !== conn)
            return s;
        const c = Object.assign({}, s);
        c[field] = value;
        return c;
    });
}

function same(a, b) {
    if (typeof a === "number" && typeof b === "number")
        return Math.abs(a - b) < 0.005;
    return (a ?? null) === (b ?? null);
}

function changes(draft, outputs) {
    let n = 0;
    for (const s of draft) {
        const o = outputs.find(x => x.now.output === s.output);
        if (!o)
            continue;
        for (const f of FIELDS)
            if (!same(s[f], o.now[f]))
                n++;
        const m = s.mode, k = o.now.mode;
        if (m.width !== k.width || m.height !== k.height || Math.abs(m.refresh - k.refresh) > 0.5)
            n++;
    }
    return n;
}

function logical(s) {
    const turned = s.transform % 2 === 1;
    const w = turned ? s.mode.height : s.mode.width;
    const h = turned ? s.mode.width : s.mode.height;
    const k = s.scale > 0 ? s.scale : 1;
    return [Math.round(w / k), Math.round(h / k)];
}

function modes(output) {
    const seen = {};
    const out = [];
    for (const m of output?.modes ?? []) {
        const key = m.width + "x" + m.height;
        if (seen[key])
            continue;
        seen[key] = true;
        out.push({
            width: m.width,
            height: m.height
        });
    }
    return out.sort((a, b) => b.width * b.height - a.width * a.height);
}

function rates(output, w, h) {
    const r = (output?.modes ?? []).filter(m => m.width === w && m.height === h).map(m => m.refresh);
    return r.sort((a, b) => b - a);
}

function nearest(rates, hz) {
    let best = hz;
    let gap = 0.5;
    for (const r of rates)
        if (Math.abs(r - hz) < gap) {
            gap = Math.abs(r - hz);
            best = r;
        }
    return best;
}

// A monitor's short name: the built-in panel, else its model, else the port.
function name(o) {
    if (o.panel)
        return "Built-in";
    return o.model || o.now.output;
}

function options(outputs) {
    if (outputs.length < 2)
        return [];
    const main = outputs.find(o => o.main) ?? outputs[0];
    const others = outputs.filter(o => o !== main).map(name).join(", ");
    const out = [
        {
            kind: "extend",
            output: null,
            title: "Extend",
            sub: outputs.map(name).join(" + ")
        },
        {
            kind: "mirror",
            output: null,
            title: "Mirror",
            sub: others + " shows " + name(main)
        }
    ];
    for (const o of outputs)
        out.push({
            kind: "only",
            output: o.now.output,
            title: "Only " + name(o),
            sub: outputs.filter(x => x !== o).map(name).join(", ") + " off"
        });
    return out;
}
