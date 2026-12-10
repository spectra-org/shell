.pragma library

// The status group: the shown entries next to `status` share its pill.
// A run of shown groupable entries (nothing else shown between them) with
// `status` in it and at least two entries is one group; hidden entries
// neither join nor break a run.
//   entries: the bar's entry names; shown: per entry, whether it takes space
// Returns {per: [{grouped, joined, first, last}] by entry index (joined:
// after another of its group; first/last: the pill pads before/after it),
// groups: [{from, to}] by entry index}.

const GROUPABLE = ["status", "wifi", "bluetooth", "battery", "audio", "nextcloud", "connect"];

function groups(entries, shown) {
    const per = [];
    const out = [];
    let run = [];
    const close = () => {
        if (run.length > 1 && run.some(i => entries[i] === "status")) {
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
        }
        run = [];
    };
    for (let i = 0; i < entries.length; i++) {
        if (!shown[i])
            continue;
        if (GROUPABLE.indexOf(entries[i]) < 0)
            close();
        else
            run.push(i);
    }
    close();
    return {
        per: per,
        groups: out
    };
}
