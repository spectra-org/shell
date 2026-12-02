# 141 App search matches descriptions and keywords
Status: done (merged 2026-11-30) · Source: you ("neat little idea") + inferred

**Decision:** app search also matches an app's desktop Keywords, GenericName and Comment, after every name match ("browser" finds Zen, "chat" finds Signal). Name matches and their fuzzy order stay as they are.
**Why:** apps are often found by what they do, not by their name; the desktop entry already says so.
**Flaws:** a description word can pull in unrelated apps; only plain word-start and substring matches count there (no fuzzy), so the list stays short.
**Open:** a `[launcher.apps] search` key to choose the fields (not built: it needs a protocol field and a config key; add it if the default is noisy); the order among keyword, generic and comment matches is a guess.
