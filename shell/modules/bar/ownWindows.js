.pragma library

// Glyphs for Spectra's own windows in the bar's workspace glyphs (102).
// Pure, so a test can call it (tools/window-symbols-test).
//
// appId: the toplevel's app id (Hyprland class)
// title: its title; read only when appId is "spectra" (the shell's own
//        process, where Quickshell gives every window the same app id) and
//        only compared with the exact titles below, never kept or sent
// returns a Material Symbols name, or "" when the window isn't Spectra's
//        (the caller then asks the desktop entries)

// Apps with their own app id (the music app runs as its own process, 102).
const byAppId = {
    "spectra-music": "music_note",
    "spectra-home": "home",
    "spectra-calendar": "calendar_month",
    "spectra-vault": "key"
};

// Windows of the shell's process (class "spectra"), by exact title.
const byTitle = {
    "Spectra Music": "music_note",
    "Spectra Home": "home",
    "Spectra Calendar": "calendar_month",
    "Spectra Settings": "settings",
    "Spectra Welcome": "waving_hand"
};

// Any other window of the shell's process.
const fallback = "looks";

function symbol(appId, title) {
    if (appId === "spectra")
        return Object.prototype.hasOwnProperty.call(byTitle, title) ? byTitle[title] : fallback;
    return Object.prototype.hasOwnProperty.call(byAppId, appId) ? byAppId[appId] : "";
}
