.pragma library

// The bar's groups: each layout group (an array in the entries, `explicit`)
// and the status group. A layout group's shown entries share one pill.
// The status group: a run of shown groupable entries (nothing else shown
// between them) with `status` in it (also an empty one, so the rest still
// share a pill); a layout group breaks a run. Either needs two shown
// entries at least; hidden entries neither join nor break a run.
//   entries:  the bar's entry names (groups flattened)
//   shown:    per entry, whether it takes space
//   explicit: the layout's groups, [first, last] entry indices (default none)
// Returns {per: [{grouped, joined, first, last}] by entry index (joined:
// after another of its group; first/last: the pill pads before/after it),
// groups: [{from, to}] by entry index, top to bottom}.

const GROUPABLE = ["status", "wifi", "bluetooth", "battery", "audio", "nextcloud", "connect"];

function groups(entries, shown, explicit) {
    const per = [];
    const out = [];
    const mark = run => {
        if (run.length < 2)
            return;
        out.push({
            from: run[0],
            to: run[run.length - 1]
        });
        run.forEach((i, k) => {
            per[i] = {
                grouped: true,
                joined: k > 0,
                first: k === 0,
                last: k === run.length - 1
            };
        });
    };
    const inLayout = [];
    for (const g of explicit ?? []) {
        const run = [];
        for (let i = g[0]; i <= g[1] && i < entries.length; i++) {
            inLayout[i] = true;
            if (shown[i])
                run.push(i);
        }
        mark(run);
    }
    let run = [];
    let status = false;
    const close = () => {
        if (status)
            mark(run);
        run = [];
        status = false;
    };
    for (let i = 0; i < entries.length; i++) {
        if (inLayout[i]) {
            close();
            continue;
        }
        if (entries[i] === "status")
            status = true;
        if (!shown[i])
            continue;
        if (GROUPABLE.indexOf(entries[i]) < 0)
            close();
        else
            run.push(i);
    }
    close();
    out.sort((a, b) => a.from - b.from);
    return {
        per: per,
        groups: out
    };
}
