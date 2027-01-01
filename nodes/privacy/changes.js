.pragma library

// The starts and stops between two privacy@1 states: [{on, what, apps}].
// None for the first state (nothing started, it was already so).
function diff(a, b) {
    const out = [];
    if (!a || !b)
        return out;
    if (a.sharing !== b.sharing)
        out.push({
            on: b.sharing,
            what: "share",
            apps: []
        });
    for (const [what, key] of [["mic", "micApps"], ["camera", "cameraApps"]]) {
        const came = b[key].filter(x => !a[key].includes(x));
        const went = a[key].filter(x => !b[key].includes(x));
        if (came.length > 0)
            out.push({
                on: true,
                what: what,
                apps: came
            });
        if (went.length > 0)
            out.push({
                on: false,
                what: what,
                apps: went
            });
    }
    return out;
}
