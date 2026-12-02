# 035 Launcher (milestone 3)
Status: done · Source: you + inferred

**Decision:** An app launcher: search, launch, close. Apps only, ranked by fuzzy match plus how often you launch each app (you). Commands (`>` calculator, power actions) come in a later milestone (you).

**Opening (inferred, same as the history panel):**
- Hyprland global shortcut `spectra:launcher`. You bind the key yourself: `hl.bind("SUPER + SPACE", (hl.dsp.global("spectra:launcher")))`. `SUPER + SPACE` is Caelestia's launcher today, and binding both is harmless, because only one shell runs at a time.
- Centered on the focused monitor, on the overlay layer. It takes the keyboard, and the search field has focus.

**Keys (inferred, your Caelestia setup with `vimKeybinds` on):**

| Key | Action |
|---|---|
| typing | search |
| `↑` / `↓`, `Ctrl+K` / `Ctrl+J`, `Ctrl+P` / `Ctrl+N`, `Shift+Tab` / `Tab` | select |
| `Enter` | launch the selected app and close |
| `Esc` or the shortcut again | close; the search is cleared |

**Search and ranking:**
- The app list comes from Quickshell's `DesktopEntries`, which reads `.desktop` files and updates live.
- Matching is fuzzy on the app name, using the vendored `fzf.js` (fzf-for-js, BSD-3). That is the matcher your Caelestia uses (`useFuzzy.apps` is off by default).
- Order: best match first. Among equal matches, the app you launch more wins, then the shorter name, then A–Z (you: frequency). An empty search lists every app, most-used first, then A–Z.
- Hidden apps go in config as exact desktop ids. Your Caelestia list carries over:
  ```toml
  [launcher]
  hidden = ["kvantummanager", "qt5ct", "qt6ct", "yazi"]
  terminal = ["kitty"]   # used for Terminal=true apps
  ```

**Launching:** detached from the shell, so a restart of `qs` doesn't kill your apps. `Terminal=true` apps run inside `terminal`.

**Frequency lives in the daemon:** it's state, and the daemon owns state files (026, 033). It goes in a new feature module, `crates/launcher` (023), saved to `$XDG_STATE_HOME/spectra/launcher.json`.

**Protocol (additive, v1):**
- The client sends `{"type":"launched","app":"<desktop id>"}`.
- When the launcher opens, it sends `{"type":"launcher"}` and gets `{"type":"launcher","counts":{...},"hidden":[...],"terminal":[...]}`, the same pattern as history. The shell reads no config file, so hidden apps and the terminal arrive here.

**Privacy (inferred):** the launcher works during a share. You open it on purpose, and it shows app names, not content.

**Flaws:**
- No automatic tests for the QML part (gaps: testing). Only the counting in the daemon is unit-tested; search quality is checked by hand.
- Counts never decay, as in Caelestia. An app you used heavily months ago stays near the top until others overtake it.
- During a share, viewers can see your most-used apps for a moment.
- Desktop-entry actions (like Firefox's "New private window") are not offered yet.
- Exact ids for `hidden`, not Caelestia's regexes. Simpler, but each variant has to be listed.
- With the daemon down, the launcher still launches apps, but hidden apps show and nothing is counted.
- Counts are written to disk on every launch, without batching. Fine at human launch rates.
- Launched apps inherit the shell's environment. Started from `nix develop`, that is the dev shell's, so kitty opened a bare bash (you, 2026-10-29). The dev run therefore starts qs outside it. Apps start in `$HOME` unless their entry sets a directory.

**Open (you: later):**
- Desktop-entry actions.
- Count decay (for example, halve every 30 days).
