.pragma library

// fprintd's finger names in words, and what the window says for its
// statuses (171, the hints table of the Fingerprint board).

const FINGERS = ["left-thumb", "left-index-finger", "left-middle-finger", "left-ring-finger", "left-little-finger", "right-thumb", "right-index-finger", "right-middle-finger", "right-ring-finger", "right-little-finger"];

// "right-index-finger" -> "Right index finger"
function finger(f) {
    const s = String(f ?? "").replace(/-/g, " ");
    return s.length > 0 ? s[0].toUpperCase() + s.slice(1) : "";
}

// The menu's short form: "Right index".
function short(f) {
    return finger(f).replace(/ finger$/, "");
}

function hand(f) {
    return String(f).startsWith("left") ? "left" : "right";
}

// The scan's hint line: {text, tint} (tint: "" | "ok" | "warn" | "err").
function hint(p, error, swipe) {
    const touch = swipe ? "Swipe your finger over the reader." : "Touch the reader with your finger, then lift it.";
    switch (error) {
    case "duplicate":
        return {
            text: "This finger is already added.",
            tint: "err"
        };
    case "failed":
        return {
            text: "That didn't work. Try again.",
            tint: "err"
        };
    case "data-full":
        return {
            text: "The reader is full. Remove a finger first.",
            tint: "err"
        };
    case "disconnected":
        return {
            text: "The reader was disconnected.",
            tint: "err"
        };
    }
    if (!p)
        return {
            text: touch,
            tint: ""
        };
    switch (p.hint) {
    case "stage-passed":
        return {
            text: swipe ? "Swipe again." : "Lift, then touch again with a slightly different part.",
            tint: "ok"
        };
    case "retry-scan":
        return {
            text: "Didn't catch that. Touch the reader again.",
            tint: "warn"
        };
    case "swipe-too-short":
        return {
            text: "Too short. Swipe your whole finger over the reader.",
            tint: "warn"
        };
    case "too-fast":
        return {
            text: "Too fast. Swipe a little slower.",
            tint: "warn"
        };
    case "finger-not-centered":
        return {
            text: "Not centred. Put the middle of your finger on the reader.",
            tint: "warn"
        };
    case "remove-and-retry":
        return {
            text: "Lift your finger and try again.",
            tint: "warn"
        };
    case "completed":
        return {
            text: "You can unlock the lock and the vault with it.",
            tint: ""
        };
    }
    return {
        text: touch,
        tint: ""
    };
}

// "Added 2 Dec" (this year) or "Added 2 Dec 2025"; unknown: "".
function added(secs, now) {
    if (secs === null || secs === undefined)
        return "";
    const d = new Date(secs * 1000);
    const n = now ?? new Date();
    const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
    const day = d.getDate() + " " + months[d.getMonth()];
    return "Added " + (d.getFullYear() === n.getFullYear() ? day : day + " " + d.getFullYear());
}

// The menus' model: the ten, an added one (fprintd's names in `added`)
// can't be picked twice.
function free(added, i) {
    return !added.includes(FINGERS[i]);
}

// The next free finger from index `i` on, walking by `step`; -1 when none.
function firstFree(added, i, step) {
    const n = FINGERS.length;
    for (let k = 0; k < n; k++) {
        const j = ((i + step * k) % n + n) % n;
        if (free(added, j))
            return j;
    }
    return -1;
}
