.pragma library

// Equal to LockInfo::default(): the lock without a daemon (Lock.defaultInfo).
var info = {
    enable: true,
    default: {
        entries: ["clock", "date", "password"],
        background: "wallpaper",
        color: "#000000",
        blur: 32
    },
    monitors: {},
    input: "main",
    input_monitors: [],
    pam_dir: null,
    animation: true,
    lock_from: "desktop",
    unlock_to: "desktop",
    animation_look: "blur",
    layout: "split",
    widgets: "cards",
    privacy: {
        media: "full",
        weather: "full",
        calendar: "full",
        notifications: "glance",
        battery: "full"
    },
    upower: true,
    at_start: false,
    fingerprint_fresh_ms: 1500
};
