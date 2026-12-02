.pragma library

// The volume keys (spectra:volume_up, volume_down). Pure, so
// tools/shortcut-test checks it without PipeWire.

// The output volume after one key press: `dir` +1 up, -1 down, by `step`
// ([bar.audio] step, default 0.05), clamped to [0, max] ([bar.audio] max,
// default 1). A volume above max drops to max. Rounded to 1/1000, so steps
// don't drift (0.1 + 0.05 stays 0.15).
function stepped(volume, dir, step, max) {
    const s = Number(step) > 0 ? Number(step) : 0.05;
    const m = Number(max) > 0 ? Number(max) : 1;
    const v = (Number(volume) || 0) + (dir < 0 ? -s : s);
    return Math.round(Math.max(0, Math.min(m, v)) * 1000) / 1000;
}
