.pragma library

// The settings window's pages (178 SE2): the rail's groups in order, each
// page's glyph, rail name and header. The apps' account pages come from
// the apps present (`apps`), Fingerprints with `[fingerprint] enable`.
//   rows(f): [{id, icon, title, group}] for f {fingerprints, apps: {music,
//            calendar, home, nextcloud, vault}}
//   words(id): {icon, title, sub}
//   resolve(id, rows): the row `id` opens ("accounts": the first app's;
//            unknown or absent: the first row)
//   match(rows, query): the rows whose name has `query` (any case)

const APPS = ["nextcloud", "calendar", "music", "home"];

const WORDS = {
    wifi: ["wifi", "Wi-Fi", "Networks and their passwords live in NetworkManager; Spectra keeps none of them."],
    bluetooth: ["bluetooth", "Bluetooth", "Pair, connect and forget devices. Pairings are BlueZ's; nothing here goes into your config."],
    devices: ["devices", "Devices", "Phones, tablets and computers paired over KDE Connect."],
    fingerprints: ["fingerprint", "Fingerprints", "Fingers fprintd has for you on this reader. Where a finger unlocks (the lock, the vault) is set in config."],
    vault: ["key", "Passwords", "The vault's sign-in stays in the vault: this opens it."],
    nextcloud: ["cloud", "Nextcloud", "The Nextcloud account the folder sync uses."],
    calendar: ["calendar_month", "Calendar", "The calendar accounts (CalDAV, Nextcloud)."],
    music: ["music_note", "Music", "The music server's account."],
    home: ["home", "Home", "The Home Assistant account."],
    about: ["info", "About", "What is running and which config it came from. Read-only: change a line in your Nix config and switch."]
};

function words(id) {
    const w = WORDS[id] ?? ["settings", "Settings", ""];
    return {
        icon: w[0],
        title: w[1],
        sub: w[2]
    };
}

function row(id, group) {
    const w = words(id);
    return {
        id: id,
        icon: w.icon,
        title: w.title,
        group: group
    };
}

function rows(f) {
    const out = ["wifi", "bluetooth", "devices"].map(id => row(id, "Connections"));
    if (f.fingerprints)
        out.push(row("fingerprints", "Security"));
    const apps = f.apps ?? {};
    for (const a of APPS)
        if (apps[a])
            out.push(row(a, "Accounts"));
    if (apps.vault)
        out.push(row("vault", "Accounts"));
    out.push(row("about", ""));
    return out;
}

function resolve(id, list) {
    if (id === "accounts") {
        const a = list.find(r => r.group === "Accounts");
        if (a)
            return a.id;
    }
    return list.some(r => r.id === id) ? id : list[0].id;
}

function match(list, query) {
    const q = query.trim().toLowerCase();
    return q === "" ? list : list.filter(r => r.title.toLowerCase().includes(q));
}
