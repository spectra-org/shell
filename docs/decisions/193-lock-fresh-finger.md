# 193 The lock's finger counts only a fresh touch after a lock or a wake
Status: done (you, 2026-12-24: "wokrs") · Source: you (2026-12-24, the laptop: "after hibernate the lock screen just closed itself on waking it up again"; "yes i woke it with the power button, reader is in it") + inferred (the window, its default)

**Report:** on the ThinkPad E14 Gen 7 (lid: suspend-then-hibernate, `HibernateDelaySec = 2h`, fprintd on, an enrolled finger), the lock closed by itself after a resume from hibernate; after a plain suspend (lid open) it stayed.

**Cause (confirmed by you and your journal: the finger PAM session started at the resume, 12:04:12, and the lock ended within a second, the same pattern as a deliberate finger unlock):** the only ways the shell ends a lock are a PAM `Success` (password or finger), the keyring step's skip after a finger match, `Lock.lost()` (Hyprland ended the session lock: in 0.57 only for a denied second lock or `force_unlock`) and the preview. The daemon cannot unlock: the protocol has no such message; a wake, a missing state, a reconnect, `lock_at_once` going off and the start lock all only lock (probe `failclosed.qml`, test `long_sleep_and_reconnect_never_drop_the_lock`). What differs on that laptop after hibernate: the E14's reader is in the power button, and a resume from hibernate needs that button (a lid opens a suspend only). Such readers keep the press and fprintd matches it when the next verify starts: the lock's finger, re-armed within a second of the wake since 192 (0.25 s retries, `rearm`), gets an at-once match: a real fprintd match, but no deliberate touch. The gap is 171's (any match counts); 192's faster re-arm made it likely.

**Decision:**
- A finger match within `[lock] fingerprint_fresh_ms` (default 1500, 0-10000, 0 off; `freshAfter` in LockFingerprint) of the reader's first prompt after a lock, a wake or a re-arm is dropped (not counted as a try or a failure) and the reader asked again; a finger still on the reader then counts once the window is over. Lock's debug log says "fingerprint match right after the lock or a wake: dropped".
- Applied after every lock and wake, also a lid-open wake and the boot lock: logind does not say what woke the machine.
- `locked` no longer flaps on an unlock: the release comes before `unlocking` clears, so `reported` never reads locked in between (it went off/on/off, so `on_lock`, the rules' `locked` mode and the finger probe ran once more per unlock; probe `failclosed.qml`).
- Fail closed stays the rule for the rest: only an accepted unlock ends a lock; `lost()` keeps following the compositor (it reports an ended lock, it does not end one).

**Checked:** `tools/lock-fingerprint-test` (an at-once match is dropped, a later one counts, a wake arms it again), `tools/lock-motion-test/failclosed.qml`, `cargo test -p spectra-lock`. Not on the laptop.

**Flaws:**
- A real touch within 1.5 s of the glyph showing needs a second touch.
- A reader that hands over the kept press more than 1.5 s after the first prompt still unlocks.

**Open:** whether to start the finger only after the first key or pointer move after a wake instead (no window to tune, but a touch alone no longer wakes it).
