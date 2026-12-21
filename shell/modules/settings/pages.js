.pragma library

// The settings window's pages (178 SE2): the rail's groups in order, each
// page's glyph, rail name and header. The apps' account pages come from
// the apps present (`apps`), Fingerprints with `[fingerprint] enable` and a reader,
// Displays with `[displays] enable` (182), Plugins always (System, 184).
//   rows(f): [{id, icon, title, group}] for f {fingerprints, displays, apps: {music,
//            calendar, home, nextcloud, vault}}
//   words(id): {icon, title, sub}
//   resolve(id, rows): the row `id` opens ("accounts": the first app's;
//            unknown or absent: the first row)

const APPS = ["nextcloud", "calendar", "music", "home"];

const WORDS = {
    wifi: ["wifi", "Wi-Fi", "Networks and their passwords live in NetworkManager; Spectra keeps none of them."],
    bluetooth: ["bluetooth", "Bluetooth", "Pair, connect and forget devices. Pairings are BlueZ's; nothing here goes into your config."],
    devices: ["devices", "Devices", "Phones, tablets and computers paired over KDE Connect."],
    displays: ["desktop_windows", "Displays", "Arrange, size and mirror your monitors. Apply tries it live; keep it within the countdown or it goes back."],
    fingerprints: ["fingerprint", "Fingerprints", "Fingers fprintd has for you on this reader. Where a finger unlocks (the lock, the vault) is set in config."],
    vault: ["key", "Passwords", "The vault's sign-in stays in the vault: this opens it."],
    nextcloud: ["cloud", "Nextcloud", "Your Nextcloud sign-in: the folder sync and the apps you let use it."],
    calendar: ["calendar_month", "Calendar", "The calendar accounts (CalDAV, Nextcloud)."],
    music: ["music_note", "Music", "The music and audiobook servers' accounts."],
    home: ["home", "Home", "The Home Assistant account."],
    plugins: ["extension", "Plugins", "What your configuration turns on and where it came from. Add, remove and place them in config.toml or Nix; this page only shows them."]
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
    if (f.displays)
        out.push(row("displays", "Desktop"));
    if (f.fingerprints)
        out.push(row("fingerprints", "Security"));
    const apps = f.apps ?? {};
    for (const a of APPS)
        if (apps[a])
            out.push(row(a, "Accounts"));
    if (apps.vault)
        out.push(row("vault", "Accounts"));
    out.push(row("plugins", "System"));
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
