.pragma library

// The welcome's steps (173), each only when it applies, and their words.
//   f: {vault, nextcloud, apps: {music, calendar, home}, room, fingerprint}
//      (booleans: the step applies)

const APPS = ["music", "calendar", "home"];

function list(f) {
    const s = ["hello"];
    if (f.vault)
        s.push("vault");
    if (f.nextcloud)
        s.push("nextcloud");
    for (const a of APPS)
        if (f.apps?.[a])
            s.push(a);
    if (f.room)
        s.push("room");
    if (f.fingerprint)
        s.push("fingerprint");
    s.push("checks", "done");
    return s;
}

// The steps taken at open with the ones found since appended before the
// checks (never inserted); one that stops applying stays.
function merge(taken, now) {
    const extra = now.filter(s => !taken.includes(s));
    if (extra.length === 0)
        return taken;
    const at = taken.indexOf("checks");
    const cut = at < 0 ? taken.length : at;
    return [...taken.slice(0, cut), ...extra.filter(s => s !== "checks" && s !== "done"), ...taken.slice(cut)];
}

function isApp(id) {
    return APPS.includes(id);
}

// Steps whose button opens another window (an app's own sign-in).
function opensWindow(id) {
    return ["vault", "nextcloud", "room", "fingerprint"].includes(id) || isApp(id);
}

// The app ids (Hyprland classes) of the other processes' windows a step
// opens; the shell's own pieces (home, the fingerprints, music in the
// shell) are bound in by the design instead (Welcome.piece).
const CLASSES = {
    vault: ["spectra-vault"],
    nextcloud: ["spectra-nextcloud"],
    calendar: ["spectra-calendar"],
    music: ["spectra-music"]
};

function classes(id) {
    return CLASSES[id] ?? [];
}

const WORDS = {
    hello: {
        icon: "waving_hand",
        title: "Welcome to Spectra",
        sub: "A few things your config can't hold: your sign-ins, a finger. Every step can be skipped, and nothing here changes your config.",
        action: ""
    },
    vault: {
        icon: "key",
        title: "Start with your passwords",
        sub: "Sign in to your Bitwarden or Vaultwarden account first. The other sign-ins after this one can then be filled from it.",
        action: "Sign in to the vault"
    },
    nextcloud: {
        icon: "cloud",
        title: "Sign in to Nextcloud",
        sub: "One sign-in the other apps can use.",
        action: "Sign in to Nextcloud"
    },
    music: {
        icon: "music_note",
        title: "Music",
        sub: "Connect your music server. The app's own sign-in opens; the password stays there.",
        action: "Add account"
    },
    calendar: {
        icon: "calendar_month",
        title: "Calendar",
        sub: "Add your calendars (CalDAV, Nextcloud). The app's own sign-in opens.",
        action: "Add account"
    },
    home: {
        icon: "home",
        title: "Home",
        sub: "Connect Home Assistant. Its sign-in runs in your browser.",
        action: "Add account"
    },
    room: {
        icon: "meeting_room",
        title: "This computer's room",
        sub: "Pick the room this computer is in, so its lights and cards come first.",
        action: "Pick the room"
    },
    fingerprint: {
        icon: "fingerprint",
        title: "Fingerprint",
        sub: "Add a finger to unlock the screen with it.",
        action: "Add a finger"
    },
    checks: {
        icon: "checklist",
        title: "Checks",
        sub: "Nothing here changes your system. The fix lines are for your config.",
        action: ""
    },
    done: {
        icon: "check_circle",
        title: "All set",
        sub: "Reopen any step later from the launcher (\"Welcome\") or with spectra welcome.",
        action: ""
    }
};

function words(id) {
    return WORDS[id] ?? WORDS.hello;
}

function title(id) {
    return words(id).title;
}

// What the waiting pill names while a step's window is out.
const WAITS = {
    vault: "the vault sign-in",
    nextcloud: "the Nextcloud sign-in",
    music: "Music's sign-in",
    calendar: "Calendar's account",
    home: "Home's sign-in",
    room: "the room",
    fingerprint: "the finger"
};

function waitFor(id) {
    return WAITS[id] ?? "the other window";
}
