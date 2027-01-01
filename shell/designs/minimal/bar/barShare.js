.pragma library

// Where a bar shows the share chip: "sharing" (that entry places it),
// "privacy" (its pill holds it), "modes" (in the pill), "end" (the bar's
// end: a share never goes unseen) or "" (no chip: not sharing, or another
// look).
//   entries: the bar's entries; look: its share look; modes: the modes on
function at(entries, look, modes) {
    if (look !== "chip" || (modes ?? []).indexOf("sharing") < 0)
        return "";
    const e = entries ?? [];
    for (const id of ["sharing", "privacy", "modes"])
        if (e.indexOf(id) >= 0)
            return id;
    return "end";
}
