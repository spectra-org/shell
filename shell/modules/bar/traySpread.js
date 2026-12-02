.pragma library

// Tint "spread": which of `n` colours each tray app gets. Stable per app
// key: its hash picks a slot; a clash with an app before it (keys in
// sorted order) moves on to the next least-used slot, so apps differ while
// there are colours left and an app's colour depends only on the set of apps.

// FNV-1a, 32 bit.
function hash(s) {
    let h = 0x811c9dc5;
    for (let i = 0; i < s.length; i++) {
        h ^= s.charCodeAt(i);
        h = Math.imul(h, 0x01000193) >>> 0;
    }
    return h;
}

// {appKey: slot}, slots 0..n-1.
function slots(keys, n) {
    const out = {};
    if (n < 1)
        return out;
    const used = new Array(n).fill(0);
    const unique = keys.filter((k, i) => keys.indexOf(k) === i).sort();
    for (const k of unique) {
        const start = hash(k) % n;
        let best = start;
        for (let j = 1; j < n; j++) {
            const s = (start + j) % n;
            if (used[s] < used[best])
                best = s;
        }
        used[best]++;
        out[k] = best;
    }
    return out;
}
