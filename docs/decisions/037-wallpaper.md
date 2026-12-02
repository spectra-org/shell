# 037 Wallpaper (milestone 5)
Status: done · Source: you + inferred

**Decision:** The shell draws the wallpaper itself, with a Caelestia-style picker, a CLI, rotation, and wallpapers per mode (you). No external wallpaper tool (swww, hyprpaper).

**Monitors (you):**
- Per monitor, with one wallpaper for all by default.
- The background window on each monitor is a container, and the wallpaper is its first layer. Background widgets (desktop clock) and spanning one image across all three monitors come later (you) and add layers to it.

**Drawing (inferred):**
- A `Background`-layer window per monitor, in the design, with the data under `shell/modules`.
- `fit`: `cover` (default) | `contain` | `center` | `tile`.
- A hard cut on change. Transitions come later (you).

**Picker (you: "like Caelestia"):**
- Opened by the global shortcut `spectra:wallpaper`, on the focused monitor.
- A horizontal strip of thumbnails with the selected one centered, like Caelestia's.
- Typing fuzzy-searches the path relative to `dir` (`ulrich.art/mountain…`), with the launcher's matcher.
- While you browse, the selected image is previewed live on the background. `Enter` applies it, `Esc` reverts. Same keys as the launcher (035).
- `Tab` switches between all monitors (default) and this monitor only (inferred).
- It opens on the current wallpaper.

**CLI (you):**
- `spectra wallpaper` shows the current wallpaper per monitor.
- `spectra wallpaper set <path> [--monitor <match>]`, where `match` works as in the bar: a role, a port or `desc:`.
- `spectra wallpaper random`.

**Reactions (you):** for each monitor, the first rule that applies wins:
1. **Sharing:** while any monitor or region is shared, **every** monitor shows `modes.sharing`, a safe wallpaper (you, after acceptance 2026-10-30), so switching the shared screen never leaks. It goes back when the privacy hold releases (all shares off for `[sharing] hide_delay_ms`, 2 s), which already bridges Vesktop's preview → real share gap (~1 s, logged). `share_linger_s` (default 0, you: "takes so long") adds extra time for apps with a longer gap. Window shares change nothing, because a window capture never includes the background (030).
2. **Other modes:** `modes.<mode>` applies to all monitors, for example `gaming`.
3. **Your pick**, or the current rotation image.
- When the mode ends, the previous wallpaper comes back.

**Rotation (you):**
- Every `minutes`, a random image from `dir`, or from `rotation.folder`. Never the current one, and never one in `private`.
- A pick by hand restarts the timer.

**Private folders (inferred, your `nsfw` folder):**
- `private = ["nsfw"]` lists subfolders of `dir`.
- The picker hides them during any share. Rotation never uses them.

**Config (shape):**
```toml
[wallpaper]
enable = true
dir = "~/Pictures/Wallpapers"
fit = "cover"
default = "ulrich.art/mountain-sketches.jpg"   # until your first pick; optional
private = ["nsfw"]
share_linger_s = 0                   # safe wallpaper extra seconds after the 2 s hold; 0-3600

[wallpaper.rotation]
enable = false
minutes = 30
folder = ""                          # subfolder of dir; "" = all of dir

[wallpaper.modes]
sharing = "bluegalaxy.jpg"           # relative to dir, or absolute
# gaming = "…"

[[wallpaper.monitors]]               # first match wins, as in the bar (036)
match = "comms"
fit = "contain"
```

**Daemon (inferred):**
- A new feature module, `crates/wallpaper` (023).
- It scans `dir` for images (jpg, jpeg, png, webp), runs rotation, resolves the mode rules, and remembers your picks in `$XDG_STATE_HOME/spectra/wallpaper.json`, so they survive restarts.
- Protocol (additive, v1):
  - `state.wallpaper` = `{"DP-1":{"path":"/abs…","fit":"cover"},…}`, resolved per monitor.
  - `{"type":"wallpapers"}` gets the list for the picker, the launcher pattern (035).
  - `{"type":"wallpaper","path":…,"monitor":…}` sets your pick.
  - The preview is local to the shell and is never sent.

**Flaws:**
- **Nothing to migrate.** Your Caelestia picks live in `~/.local/state/caelestia/wallpaper/path.txt`, so spectra starts from `default` (you: accepted), or black without it.
- **Thumbnails** are decoded at reduced size by Qt from the full image, every time the picker opens. That's fine for your 54 images. It's slow for a folder of thousands. A thumbnail cache can come later.
- **The first stream frame can show the real wallpaper.** Switching follows the share event, which is fast but not instant. With Vesktop that first stream is its local preview, and the 2 s hold keeps the real share safe from its first frame (Vesktop's gap is ~1 s). An app with a longer gap leaks its first frame unless you raise `share_linger_s`. Privacy rule 010 still holds: don't share a monitor if you can't afford a leak.
- **Hiding a folder is not encryption.** `private` only keeps the folder out of the picker and out of rotation. `spectra wallpaper set` still accepts any path.
- **A gaming wallpaper is rarely seen.** A fullscreen game covers its monitor, so it only shows on the others.
- **Mode conflicts:** "sharing beats other modes" is a fixed order for the wallpaper only. 020's general rule (priority vs exceptions) is still deferred.
- **Files that disappear:** a deleted or unreadable image falls back to the next rule: the per-monitor pick, then the default pick (which rotation sets), then `default` from config, then black (a `null` path). It never shows a broken image.
- **A lagged bus keeps the safe image.** If the wallpaper module misses bus events, every monitor shows the safe image until the next share event. It errs on the safe side.
- **No layer without an entry.** When the module is off or the daemon is down, the shell draws no background, so whatever is below shows (hyprpaper, swww, or Hyprland's own background).
- **The full image stays in memory** on every monitor, about 30–60 MB per 4K image. Caelestia pays the same cost.
- **All three monitors show the safe image during a share**, even unshared ones. It returns 2 s after the last share stops (plus `share_linger_s`).
- **The picker follows the 2 s hold, not `share_linger_s`.** With a linger set, it may list `nsfw` while the safe image still shows.
- **A config path that does not exist** (`default`, `modes.*`) is logged at daemon start, and the rule falls through.
- **`./` and `..` in `private` and `rotation.folder` are errors,** not normalized. A config with `./nsfw` fails to load until you write `nsfw`.

**Rulings (plan, 2026-10-30):**
- **Share exposure is immediate and sticky.**
  - Every monitor or region share exposes its monitor at once.
  - A share with no monitor name, or of unknown kind, exposes all monitors (009 fail-safe). A window share exposes nothing.
  - The set clears only when the privacy hold releases (all shares off for `hide_delay_ms`). Stopping one of two monitor shares keeps both safe until both end.
  - The wallpaper module uses only "any monitor exposed" (acceptance change): all monitors go safe, and the linger starts when the set clears. The per-monitor set stays in the event for later use.
- **Manual `spectra mode sharing on`** with no share detected applies the safe wallpaper to all monitors. Auto sharing mode follows exposure only.
- **Mode order:** exposure (sharing) first, then the other modes in `Mode` order (only `gaming` today).
- **Picks:**
  - A pick for all monitors sets `default` and clears every per-monitor pick. A pick for one monitor pins it.
  - Rotation replaces only `default`, so pinned monitors stay pinned.
  - Picks are stored by monitor name (port), resolved from the `match` at pick time.
- **`spectra wallpaper set <path>`** takes a path relative to the current directory, or absolute. The CLI checks that it is a file. Paths relative to `dir` are for config keys only (`default`, `modes.*`). The daemon ignores a pick whose file is missing, with a log line.
- **Picker keys:** ←/→, `Ctrl+H`/`Ctrl+L`, `Ctrl+P`/`Ctrl+N`, `Ctrl+K`/`Ctrl+J` and ↑/↓ move. `Tab` toggles all monitors / this monitor and does not move. `Enter` applies, `Esc` reverts.
- **`[[wallpaper.monitors]]`** overrides `fit` only.
- **No entry, no layer:** the shell draws a background only for monitors with an entry in `state.wallpaper`. A `null` path draws black. `enable = false` sends `{}`, so other wallpaper tools show through. Daemon down: no layer (Hyprland's own background) and the picker has an empty list.
- **Role lookup** lives in core as `Roles::slot`, so the wallpaper crate does not depend on another feature crate.
- **`private` and `rotation.folder`** reject `./` and `..` components, so a folder cannot name itself differently from the scan.

**Open (you: later):**
- Spanning one image across all monitors.
- Background widgets (desktop clock).
- Colors from the wallpaper (019).
- Transitions.
