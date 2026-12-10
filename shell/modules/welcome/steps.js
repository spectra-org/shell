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
    s.push("keys", "checks", "done");
    return s;
}

function isApp(id) {
    return APPS.includes(id);
}

// Steps whose button opens another window (an app's own sign-in).
function opensWindow(id) {
    return ["vault", "nextcloud", "room", "fingerprint"].includes(id) || isApp(id);
}

const WORDS = {
    hello: {
        icon: "waving_hand",
        title: "Welcome to Spectra",
        sub: "A few things your config can't hold: your sign-ins, a finger, your keys. Every step can be skipped, and nothing here changes your config.",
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
    keys: {
        icon: "keyboard",
        title: "Keys",
        sub: "",
        action: ""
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
