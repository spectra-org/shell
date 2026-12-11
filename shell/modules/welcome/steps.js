.pragma library

// The welcome's steps (173), each only when it applies, and their words.
//   f: {wifi, vault, nextcloud, apps: {music, calendar, home}, room,
//      fingerprint} (booleans: the step applies)

const APPS = ["music", "calendar", "home"];

function list(f) {
    const s = ["hello"];
    // Before the vault: signing in to it needs the network.
    if (f.wifi)
        s.push("wifi");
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

// Steps with a goal of their own (a network, a sign-in, a finger): passed
// without it they are not done.
function hasGoal(id) {
    return ["wifi", "vault", "nextcloud", "room", "fingerprint"].includes(id) || isApp(id);
}

// The next step from index `i` by `dir` (1 or -1) that was not passed by
// itself (`auto`: {id: why}); at the ends it stays.
function step(steps, i, dir, auto) {
    for (let j = i + dir; j >= 0 && j < steps.length; j += dir)
        if (!auto[steps[j]])
            return steps[j];
    return steps[i];
}

// How the rail marks a step: "current", "auto" (passed by itself), "done"
// (its goal reached, passed without one, or it stopped applying), "skip"
// or "".   s: {current, auto, done, applies, passed, skipped}
function mark(id, s) {
    if (id === s.current)
        return "current";
    if (s.auto[id])
        return "auto";
    if (s.done || !s.applies || (s.passed && !hasGoal(id)))
        return "done";
    if (s.skipped)
        return "skip";
    return "";
}

// Steps whose button opens another window (an app's own sign-in).
function opensWindow(id) {
    return ["vault", "nextcloud", "room"].includes(id) || isApp(id);
}

// The app ids (Hyprland classes) of the other processes' windows a step
// opens; the shell's own pieces (home, music in the shell) are bound in by
// the design instead (Welcome.piece).
const CLASSES = {
    vault: ["spectra-vault"],
    nextcloud: ["spectra-nextcloud"],
    calendar: ["spectra-calendar"],
    music: ["spectra-music"]
};

function classes(id) {
    return CLASSES[id] ?? [];
}

// Other polkit agents' windows: the welcome (an Overlay layer with the
// keyboard) steps aside for them. Spectra's own sheet maps above it.
const PROMPTS = ["polkit-gnome-authentication-agent-1", "hyprpolkitagent", "org.kde.polkit-kde-authentication-agent-1", "lxqt-policykit-agent", "polkit-mate-authentication-agent-1"];

function isPrompt(cls) {
    return PROMPTS.includes(cls);
}

// icon, the rail's name, title, text and the step's button (an app's own
// sign-in; "" when the step has none or draws its own panel). Buttons fit
// the action row's fixed main slot.
const WORDS = {
    hello: {
        icon: "waving_hand",
        name: "Welcome",
        title: "Welcome to Spectra",
        sub: "A few things your config can't hold: your sign-ins, a finger. Every step can be skipped, and nothing here changes your config.",
        action: ""
    },
    wifi: {
        icon: "wifi",
        name: "Wi-Fi",
        title: "Connect to Wi-Fi",
        sub: "The sign-ins after this need the network. Passed by itself on Ethernet or when already connected.",
        action: ""
    },
    vault: {
        icon: "key",
        name: "Passwords",
        title: "Start with your passwords",
        sub: "Sign in to your Bitwarden or Vaultwarden account. The other sign-ins can then be filled from it.",
        action: "Sign in"
    },
    nextcloud: {
        icon: "cloud",
        name: "Nextcloud",
        title: "Sign in to Nextcloud",
        sub: "One sign-in the other apps can use.",
        action: "Sign in"
    },
    music: {
        icon: "music_note",
        name: "Music",
        title: "Music",
        sub: "Connect your music server. The app's own sign-in opens; the password stays there.",
        action: "Add account"
    },
    calendar: {
        icon: "calendar_month",
        name: "Calendar",
        title: "Calendar",
        sub: "Add your calendars (CalDAV, Nextcloud). The app's own sign-in opens.",
        action: "Add account"
    },
    home: {
        icon: "home",
        name: "Home",
        title: "Home",
        sub: "Connect Home Assistant. Its sign-in runs in your browser.",
        action: "Add account"
    },
    room: {
        icon: "meeting_room",
        name: "This computer's room",
        title: "This computer's room",
        sub: "Pick the room this computer is in, so its lights and cards come first.",
        action: "Pick the room"
    },
    fingerprint: {
        icon: "fingerprint",
        name: "Fingerprint",
        title: "Add a fingerprint",
        sub: "Unlock the screen and the vault with a finger. Pick one, then touch the reader until the print fills.",
        action: ""
    },
    checks: {
        icon: "checklist",
        name: "Checks",
        title: "Checks",
        sub: "Nothing here changes your system. The fix lines are for your config.",
        action: ""
    },
    done: {
        icon: "check_circle",
        name: "All set",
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
    prompt: "the password prompt"
};

function waitFor(id) {
    return WAITS[id] ?? "the other window";
}
