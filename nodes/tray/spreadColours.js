.pragma library

// Tint "spread": the scheme's accents, far apart in hue. The primary first,
// then tertiary and secondary, then again and again the palette role
// farthest in hue from those picked; each at least `gap` from all others,
// at most `most`, greys (saturation under `minSat`) left out. A wallpaper
// scheme gives about eight (blue, green, red, yellow, purple among them);
// a scheme without palette roles one to three.

const gap = 20 / 360;
const most = 10;
const minSat = 0.25;

function hueDist(a, b) {
    const x = Math.abs(a - b);
    return Math.min(x, 1 - x);
}

// `theme`: the Theme singleton (roles and paletteNames).
function colours(theme) {
    const picked = [theme.primary];
    const usable = c => c !== undefined && c.hslHue >= 0 && c.hslSaturation >= minSat;
    const far = c => picked.reduce((m, p) => Math.min(m, hueDist(c.hslHue, Math.max(0, p.hslHue))), 1);
    for (const c of [theme.tertiary, theme.secondary]) {
        if (usable(c) && far(c) >= gap)
            picked.push(c);
    }
    let rest = (theme.paletteNames ?? []).map(n => theme[n]).filter(usable);
    while (rest.length > 0 && picked.length < most) {
        let best = 0;
        for (let i = 1; i < rest.length; i++) {
            if (far(rest[i]) > far(rest[best]))
                best = i;
        }
        if (far(rest[best]) < gap)
            break;
        picked.push(rest[best]);
        rest = rest.filter((_, i) => i !== best);
    }
    return picked;
}
