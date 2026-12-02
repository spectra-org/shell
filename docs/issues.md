# Issues

The repo's issue list: what the user found while integrating Spectra into their configuration. Triaged 2026-11-26 against branch `test`; nothing here is fixed yet unless marked solved. A fix starts with a decision (docs/decisions/), as always. Related: [gaps.md](decisions/gaps.md).

**Context (you):** their Stylix has no polarity ("either"). The goal: Stylix does fonts, cursor, icons, the base GTK/Qt theme and boot only; Spectra owns every live colour and light/dark at runtime. Note: [`theming: nix/home/fallback.nix`](https://github.com/spectra-org/theming/blob/master/nix/home/fallback.nix) passes `stylix.polarity` into the fallback theme's `mode` as is, so "either" ends up as `mode = "either"` in the fallback files (harmless in `gtk.css`, where it is a comment; check the others when issue 13 is built; the fallback should map "either" to dark; done in 131).

| # | Title | Status | Proposed fix |
|---|---|---|---|
| 1 | Shell load fails: missing `shell/platform/qmldir` | solved | none (the `shell-load` flake check) |
| 2 | Keyring prompt before the lock-screen unlock | solved (went away by itself, you 2026-11-30) | none; reopen with the journal if it returns |
| 3 | `passwords_fill` types while modifiers are held | solved | none (121 addendum) |
| 4 | Stats overlay can land on the main monitor | solved | roles for `stats.monitor`; never main or game monitor |
| 5 | Monitor options that take only connectors | solved | accept selectors in stats and sharing indicator monitors |
| 6 | Home Assistant area as a runtime choice | solved | none (121) |
| 7 | Obsidian vaults added at runtime | solved | none (`spectra-theming obsidian add`) |
| 8 | Vesktop themes folder vs Home Manager backup | solved | none (copies, not links; b7cf8867) |
| 9 | base16 YAML path for `theme.scheme` / `music.scheme` | solved (131) | accept a path and read base16 YAML |
| 10 | Stylix colour targets off for all `theming.apps` | solved (131, `stylixTargetsOff`) | opt-in list turning off every Stylix target of an app |
| 11 | Element: `use_system_theme = true` | solved (131) | set it in the element hm block |
| 12 | Missing live templates (atuin, Qt/Kvantum, Dark Reader, palette file) | solved but Dark Reader (131, 133: kvantum; Dark Reader per 16) | built-in palette and kvantum targets; Dark Reader per 16 |
| 13 | Write dconf `color-scheme` live | solved (132, awaiting your test) | the `dconf` target, experimental, off by default |
| 14 | Switch icon variant live (dconf, qt5ct/qt6ct) | partly solved (132) | dconf done; qt5ct/qt6ct open (no include) |
| 15 | Regenerate Kvantum live | solved for new apps (133, experimental, awaiting your test) | the `kvantum` target; running apps keep theirs (no watcher) |
| 16 | Dark Reader and qutebrowser follow the live mode | documented (131, 133: measured) | Dark Reader: automation "system" via the portal; colours static |
| 17 | color-scheme published without the theming service | solved (132, awaiting your test) | `spectra-theming portal`, D-Bus activated |
| 18 | Accessibility flag as a composable wrapper function | solved | none (105 addendum) |
| 19 | Stylix's switch writes dconf `color-scheme` over the dconf target | solved (133, awaiting your test) | `spectra-theming after-switch` after `dconfSettings` |
| 20 | Vesktop's splash colours are static | documented (133), fix in your configuration | a writable settings.json; Vesktop records the live colours itself |
| 21 | Teams (Electron) ignores a live light/dark switch | solved on `live-scheme` (134), awaiting your test | `teams` target: the Electron loader sets `themeSource`; `appearance.followSystemTheme` in your config |

## 1. Shell fails to load: missing `shell/platform/qmldir` (FocusGrab)
- **Status:** solved (2026-11-27).
- **Details:** since 125df25f the shell imports `shell/platform` (FocusGrab) as a directory; Quickshell's `qs:@` URLs (the installed shell) don't resolve implicit directory imports, so the installed shell failed to load while a plain `qs -p shell/shell.qml` in the repo worked. Wanted: the qmldir, a test that loads the real shell through Quickshell, a lint that every `import "<dir>"` target has a qmldir.
- **Solved so far:** the qmldir (69c3a075) and the lint `crates/spectra/tests/qmldir.rs` (6c12a609; every imported directory needs a complete qmldir). The real-load test: the `shell-load` flake check builds the package's shell tree (`nix/shell-files.nix`, which the package copies) and loads it with the pinned qs on a headless sway (weston has no layer shell) for 10 s, failing on any QML error; with `shell/platform/qmldir` removed it fails with "FocusGrab is not a type". `docs/running.md` (shell load check limits) says why the manual load check missed it: without Wayland most windows never load.
- **Files:** `shell/platform/qmldir`, `crates/spectra/tests/qmldir.rs`, `nix/shell-files.nix`, `nix/flake/checks.nix`, `tools/shell-load/run.sh`, `docs/running.md`, `shell/AGENTS.md`.
- **Proposed fix:** a flake check that builds the installed shell (the `qs:@` form) and loads it with qs on a headless Wayland compositor (weston, as the theming probes do) with `SPECTRA_LOCK_PREVIEW=1` and a temp socket, failing on any QML error in the log.

## 2. Keyring unlock prompt appears before the lock-screen unlock
- **Status:** solved: the prompt stopped by itself (you, 2026-11-30); 111 covers Spectra's own readers. Reopen with `journalctl --user -b | grep -i "secret\|keyring"` if it returns.
- **Details:** Spectra's own readers never prompt: [`kit: crates/secret`](https://github.com/spectra-org/kit/blob/master/crates/secret) `get/set/delete` never call `Unlock`; music, calendar, home and the vault wait for the login collection to unlock; the lock sends `keyring_wake` before PAM so a crashed gnome-keyring is reactivated. Not covered: a prompt caused by something else reading or creating items (their own autostart, other apps, a new sign-in's `store_new`). Their configuration has its own `await-keyring-unlock` autostart step and its polkit setup starts gnome-keyring by hand, which could also race the PAM unlock. No repro on `test`.
- **Files:** [`kit: crates/secret`](https://github.com/spectra-org/kit/blob/master/crates/secret), `docs/decisions/111-keyring-wait.md`, `crates/lock`, their configuration's autostart and polkit setup.
- **Proposed fix:** get the prompt's requester from the journal (the `org.freedesktop.secrets` caller); if it is Spectra, add the missing path to 111's tests; if not, document the ordering in docs/setup (the lock's PAM unlock first, no second keyring start).

## 3. `passwords_fill` types while the bind's modifiers are still held
- **Status:** solved (2026-11-26, 121 addendum): `programs.spectra.hyprland` writes the fill bind with `release = true`.
- **Details:** the vault never types while a modifier is down (`output/mods.rs`, `ModifierProbe`, waits up to 1 s, then falls to the bubble), but only where it can read `/dev/input` (EVIOCGKEY); otherwise the probe says "unknown" and only the fill key's release plus `[type] delay_ms = 300` guard it. Nothing in the Nix modules grants that read access (only the FIDO udev rule), so on their setup the guard is likely unknown, which is why a bind on release is their workaround (recommended in docs, "not required").
- **Files:** [`vault: crates/vault-service/src/output/mods.rs`](https://github.com/spectra-org/vault/blob/master/crates/vault-service/src/output/mods.rs), `output/typer.rs`, `autofill/binds.rs`, `docs/running.md` (vault entry), their `modules/desktop/spectra/keybinds.nix`.
- **Proposed fix:** `programs.spectra.hyprland` writes `spectra:passwords_fill` binds with `release = true` itself (it already adds the `description`); say so in the autofill option text. Reading modifiers without `/dev/input` (e.g. from the compositor) stays a separate idea.

## 4. Stats overlay `pick_monitor` can land on the main monitor
- **Status:** solved (120 addendum, 2026-11-26).
- **Details:** `pick_monitor` (`crates/stats/src/place.rs`) returns the override whenever it exists and differs from the game monitor, even if it is main; without an override it takes the monitor right of (else left of) the game's monitor, or of the largest one with no game. That is the largest monitor, not the `main` role, and the game's monitor is not always main, so it can land on main. `stats.monitor` is a connector only (`Option<String>`, matched by `m.name`), unlike the widgets (120's selectors). 025 had stats beside the call on comms by design ("right of the game"); the user wants never main, never the game's monitor. 120's "Show on" map is off by default (user: "not good, don't want that"), so the pick has to come from config and roles.
- **Files:** `crates/stats/src/place.rs`, `crates/stats/src/lib.rs` (`pick`, `Config.monitor`), `crates/core/src/model/desktop.rs` (`Roles`), decisions 025, 120.
- **Proposed fix:** `stats.monitor` takes a selector (role, `desc:`, connector); `pick_monitor` filters out the main and the game's monitor first, then prefers the override, then `comms`, then the nearest other; with none left it shows nothing. A test per case.

## 5. Every monitor option should accept roles
- **Status:** solved (120 addendum, 2026-11-26).
- **Details:** roles, `make:/model:/serial:/desc:` and connectors are accepted by `[monitors]`, widget `monitor`/`follow_monitors` (media, weather, calendar, home, music), `[wallpaper.monitors]`, bar and lock `match`, OSD, `theme.monitor`, brightness `ignore`. Still connector-only: `stats.monitor` (issue 4) and `[sharing.indicator] monitors` as a list ("a scope or a list of monitor names"; `shell/modules/sharing/scope.js` compares names; the scope `comms` exists). `sharing.indicator.frame_monitors` is a scope (`shared`/`all`), no names. Not audited per unit: `lock.input_monitors`, gaming and capture monitors (their values come from Hyprland names, not config).
- **Files:** `crates/stats`, `crates/core/src/model/sharing.rs`, `shell/modules/sharing/scope.js`, `crates/spectra/src/config.rs`, `docs/options.md`.
- **Proposed fix:** resolve the list entries of `sharing.indicator.monitors` with `Roles::selects` in the daemon (publish resolved names), same for stats; add a test that every `monitor*` option text names its selector kinds or is whitelisted.

## 6. Home Assistant `home.settings.area` as runtime
- **Status:** solved (121, merged 2026-11-25).
- **Details:** the room is chosen in the app (HA1 "This computer" card, `spectra-home area <id|name>|--default`), kept in `home/choices.json` per account; the config's `area` is only the default and the choice wins (the option text says so).
- **Files:** [`home: /`](https://github.com/spectra-org/home) (`home-core/src/config.rs`), `docs/decisions/121-runtime-home-area-fill-key.md`.
- **Proposed fix:** none; they can drop `area` from their Nix.

## 7. Obsidian vaults added at runtime
- **Status:** solved (d3240b5c, 116 addendum; b7cf8867 copies).
- **Details:** `spectra-theming obsidian list|add|remove` keeps vaults in `obsidian-vaults.json` and the service copies the snippet into `<vault>/.obsidian/snippets/spectra.css`; the Nix `obsidian.vaults` list is optional. Obsidian's own "enable snippet" switch is never written (revert rules, 116); `status` says where it is still off.
- **Files:** [`theming: crates/theming-core/src/vaults.rs`](https://github.com/spectra-org/theming/blob/master/crates/theming-core/src/vaults.rs), [`theming: README.md`](https://github.com/spectra-org/theming/blob/master/README.md).
- **Proposed fix:** none.

## 8. Vesktop themes folder vs Home Manager backup
- **Status:** solved (b7cf8867 "Obsidian and Vesktop get copies in their own folders, not links").
- **Details:** the old design linked `~/.config/vesktop/themes` to theming's folder, so an existing empty folder plus a `themes.hm-backup` made activation fail. Now Home Manager links nothing there (`links.vesktop` is gone); the service copies `spectra.theme.css` into the folder, makes it if missing, never removes it, and only when Vesktop's config folder exists. Their leftover `themes.hm-backup` is theirs to delete once; restart Vesktop once after the switch. Open elsewhere: light-mode code blocks (gaps Later).
- **Files:** [`theming: nix/home`](https://github.com/spectra-org/theming/blob/master/nix/home) (removed option), [`theming: README.md`](https://github.com/spectra-org/theming/blob/master/README.md) (Vesktop paragraph), [`theming: crates/theming-core/src/targets/vesktop_tests.rs`](https://github.com/spectra-org/theming/blob/master/crates/theming-core/src/targets/vesktop_tests.rs).
- **Proposed fix:** none; confirm on their next switch.

## 9. `theme.scheme` / `music.scheme` should accept a base16 YAML path
- **Status:** open.
- **Details:** `scheme` is a name (1-64 chars of a-z, 0-9, `-`) of a shipped scheme or a user `<name>.json` (`crates/theme/src/lib.rs` `resolve`, `valid_name`); no path, no YAML. The same Stylix seed file (base16 YAML) cannot feed both Stylix and Spectra. `music.theme.scheme` takes the same name.
- **Files:** `crates/theme/src/lib.rs`, `crates/theme/src/config.rs`, `crates/theme/src/base16.rs`, [`music: /`](https://github.com/spectra-org/music) (`theme.scheme`), `docs/options.md`.
- **Proposed fix:** a `scheme` that is an absolute path (or `~/`) to a base16 YAML (`base00`-`base0F`, `scheme`, `variant`) is parsed into roles + `base16` the way `base16.rs` maps them; names stay as they are; a bad file warns and falls back (the existing path). Light/dark from the YAML's `variant`.

## 10. Turn off Stylix's colour target for every app in `theming.apps`
- **Status:** partly solved.
- **Details:** `stylixOff` runs only for `terminalApps` (yazi, bat, fzf; fish through its own line when `kitty` or `fish` is on). Not touched: btop, qutebrowser, zen-browser, kitty, tmux, vesktop/nixcord, nvim, starship, obsidian, delta/atuin/lsd; gtk stays on purpose (`extraCss` import). Their configuration switches off btop, qutebrowser and zen-browser in its Stylix setup. Why it is not automatic (116): Stylix colours are the fallback, so the hook targets (qutebrowser, nvim, starship, fish, zen) restore "your values" on `off`; with the Stylix target off those values are empty. The fallback theme itself comes from `config.lib.stylix.colors`, not from a target, so it survives. Pointer targets (btop, gtk, prism, obsidian) have `off` write Stylix-coloured files and need no Stylix target.
- **Files:** [`theming: nix/home`](https://github.com/spectra-org/theming/blob/master/nix/home) (`stylixOff`, `term`), [`theming: README.md`](https://github.com/spectra-org/theming/blob/master/README.md), `docs/decisions/116-live-app-theming.md`.
- **Proposed fix:** option `programs.spectra.theming.stylixTargetsOff` (list, default `[]`; `"all"` = every `apps` entry with a `stylix.targets.<x>` counterpart, a table maps names such as zen to `zen-browser`); `mkDefault false`; a note in its text that for hook targets the revert then shows the app's own colours. Add a check that lists the mapped names.

## 11. Element in apps: also set `use_system_theme = true`
- **Status:** open.
- **Details:** `hm.nix` only swaps `programs.element-desktop.package` for the loader build when `element` is in `apps`. Nothing sets `programs.element-desktop.settings.setting_defaults.use_system_theme` (no match in the repo), so Element's own theme choice can fight the injected CSS.
- **Files:** [`theming: nix/home`](https://github.com/spectra-org/theming/blob/master/nix/home), [`theming: electron/loader.js`](https://github.com/spectra-org/theming/blob/master/electron/loader.js), [`theming: README.md`](https://github.com/spectra-org/theming/blob/master/README.md) (Signal/Element).
- **Proposed fix:** in the `options ? programs.element-desktop` block set `settings.setting_defaults.use_system_theme = mkDefault true` when `on "element"`; a check that it is set.

## 12. Missing live templates: atuin, Qt/Kvantum, Dark Reader, a palette file
- **Status:** partly solved.
- **Details:**
  - atuin: built (terminal app: the `spectra` theme names the terminal palette, so kitty's live colours recolour it; `terminalApps`, `palette/atuin.toml`). Solved.
  - Qt/Kvantum (and qt5ct/qt6ct colour schemes): no target. 116 only has Prism (no kdeglobals/qt6ct route) and the shell runs `QT_QPA_PLATFORMTHEME=gtk3` (045). Kvantum built in 133 (see 15); qt5ct/qt6ct colour schemes still none.
  - Dark Reader: not live by design (116: no settings listener, no external messages, writing its storage breaks rule 1). See 16.
  - A runtime base16 palette file for other tools: `theme.json` already has a `base16` block (v1, `$XDG_STATE_HOME/spectra/theme.json`) and custom targets (`settings.targets.<name> = { template, file, reload }`) render any template, but no built-in plain file exists (YAML/JSON).
- **Files:** [`theming: crates/theming-core/src/targets.rs`](https://github.com/spectra-org/theming/blob/master/crates/theming-core/src/targets.rs), [`theming: palette`](https://github.com/spectra-org/theming/blob/master/palette), [`kit: crates/theme-file`](https://github.com/spectra-org/kit/blob/master/crates/theme-file), `docs/decisions/116-live-app-theming.md`.
- **Proposed fix:** a built-in `palette` target (include kind) writing `palette.yaml` (base16 YAML) and `palette.json` into theming's dir, its path part of the stable contract. Qt/Kvantum per 15, Dark Reader per 16.

## 13. Write dconf `color-scheme` live (gaps Later "option A")
- **Status:** solved on `style-live` (132), awaiting your test: `apps = [ "dconf" ]` (experimental, off by default), prior values in the manifest, put back by `off`/`revert` while unchanged; checked on a private bus with dconf-service. Qt "Automatic" still open (132 Open).
- **Details:** the portal backend answers `org.freedesktop.appearance color-scheme` only while the service runs and is named in portals.conf; GTK 3 and Electron apps that read dconf, and Qt "Automatic", stay on Stylix's value (with "either": whatever dconf has). 116's revert rule 1 forbids dconf writes, so this needs the recorded exception from gaps: this one key, prior value saved and restored on `off`/`revert`, a manifest entry, a revert test.
- **Files:** [`theming: crates/theming-service/src/portal`](https://github.com/spectra-org/theming/blob/master/crates/theming-service/src/portal), [`theming: crates/theming-core/src/manifest.rs`](https://github.com/spectra-org/theming/blob/master/crates/theming-core/src/manifest.rs), [`theming: README.md`](https://github.com/spectra-org/theming/blob/master/README.md) (revert rules), `docs/decisions/gaps.md`.
- **Proposed fix:** a `dconf` target (off by default, `experimental` tier, 126) writing `color-scheme` (`prefer-dark`/`prefer-light`) on each mode switch; the prior value in the manifest, restored by `off` and `revert`; a decision amending 116 rule 1. Then check Qt via `QT_QPA_PLATFORMTHEME=xdgdesktopportal` or qt6ct.

## 14. Switch the icon variant live (Papirus-Light / -Dark)
- **Status:** partly solved (132, `style-live`): `settings.icons.variants` (default Stylix's `icons.light`/`icons.dark`) through the `dconf` target's `icon-theme`. qt5ct/qt6ct open: no include in their config, Home Manager owns the file (132 Open).
- **Details:** the `icons` target (124) recolours Spectra's own app icons only. The icon theme name (dconf `icon-theme`, qt5ct/qt6ct `icon_theme`) is Stylix's and static; Stylix's polarity "either" has no variant to pick.
- **Files:** [`theming: crates/theming-core/src/icons.rs`](https://github.com/spectra-org/theming/blob/master/crates/theming-core/src/icons.rs) and `icons/`, `docs/decisions/124-themed-app-icons.md`.
- **Proposed fix:** extend 13's exception: a setting `icons.variants = { light = "Papirus-Light"; dark = "Papirus-Dark"; }`; dconf `icon-theme` written with save/restore; qt5ct/qt6ct `icon_theme` only through a file they include (they save their own settings: never edit them).

## 15. Regenerate Kvantum live with current colours and mode
- **Status:** solved for Qt apps started after a change (133, `style-followups`, experimental, awaiting your test): `apps = [ "kvantum" ]` renders a `Spectra` Kvantum theme (Stylix's Base16Kvantum templates, highlight on the primary) into theming's dir and copies it to `~/.config/Kvantum/Spectra/`; Home Manager names it in kvantum.kvconfig. A fresh offscreen Qt 6 app with `QT_STYLE_OVERRIDE=kvantum` took the light and the dark palette. Running apps keep theirs. Before (132): probed and not built: Kvantum 1.1.8 has no file watcher (running apps never re-read a theme) and finds themes only in `~/.config/Kvantum`, `~/.themes`, `~/.local/share/themes` and its package, not `XDG_DATA_DIRS`; so a target would reach Qt apps only at their start, as Stylix's static `Base16Kvantum` already does. qt6ct 0.11 watches its config folder and re-applies style and palette, the one live route, but its file is Home Manager's.
- **Details:** no Kvantum target. Kvantum reads `~/.config/Kvantum/kvantum.kvconfig` plus theme folders; writing them touches the user's config, against 116's rule 1 unless they are a pointer into theming's dir, and running Qt apps re-read the theme only on some changes (untested).
- **Files:** none yet; [`theming: crates/theming-core/src/targets.rs`](https://github.com/spectra-org/theming/blob/master/crates/theming-core/src/targets.rs) would hold it; 126 tiers; `docs/decisions/116-live-app-theming.md` (Prism/Qt notes).
- **Proposed fix:** a `kvantum` target (pointer kind, `experimental`): theming renders `Kvantum/Spectra/Spectra.kvconfig` (with the accent) into its dir; the Nix side sets `theme=Spectra` once; probe live reload of running apps before promising it.

## 16. Dark Reader and qutebrowser follow the live mode
- **Status:** documented, measured in 133: Dark Reader 4.9.135 has no managed storage, no external messages and no storage listener; its "system" automation follows the browser's system scheme (the settings portal's `color-scheme`, Spectra's while the gtk portal runs), not Zen's content scheme ([`theming: tools/zen-theming-test/extension-scheme.sh`](https://github.com/spectra-org/theming/blob/master/tools/zen-theming-test/extension-scheme.sh)). So automation `system` follows the mode live; its colours stay static. qutebrowser: the hook sets `preferred_color_scheme` before QtWebEngine starts; nothing else sets it with Stylix's qutebrowser target off.
- **Details:**
  - qutebrowser: the hook sets `colors.webpage.preferred_color_scheme` from the template's `{{mode}}`; it applies at qutebrowser's next start only (comment in `templates/qutebrowser.py`). Impossible live; the next start is right.
  - Dark Reader: not writable live (116: reads its settings at start, no change listener, no external messages). Impossible by design. The Zen content scheme (zen-content-scheme branch, merged in test: web pages' `prefers-color-scheme` follows the mode) lets sites that honour it switch without Dark Reader; Dark Reader's own automation ("follow system") is the supported route, and reads the portal/dconf scheme (13 makes that live).
- **Files:** [`theming: crates/theming-core/src/templates/qutebrowser.py`](https://github.com/spectra-org/theming/blob/master/crates/theming-core/src/templates/qutebrowser.py), [`theming: hooks/qutebrowser.py`](https://github.com/spectra-org/theming/blob/master/hooks/qutebrowser.py), `docs/decisions/116-live-app-theming.md`.
- **Proposed fix:** document both limits in [theming: README.md](https://github.com/spectra-org/theming/blob/master/README.md) and advise Dark Reader's automation setting once 13 is built.

## 17. Keep `color-scheme` published while the theming service isn't running
- **Status:** solved on `style-live` (132), awaiting your test: `programs.spectra.theming.portal.activation`; `spectra-theming portal` answers from gtk.css and the manifest (already the last mode, no new state file), `serve` takes the name over, a revert ends it. Checked on a private bus (activation, handover, `off`, revert).
- **Details:** the Spectra portal backend is part of `spectra-theming serve`: with the service stopped (or not yet started at login) the bus name is gone and the portal answers from the next backend (their dconf, i.e. Stylix's polarity); apps started in that window get the wrong scheme and GTK 4 flips when the service starts. The README states it as intended ("nothing is saved").
- **Files:** [`theming: crates/theming-service/src/portal`](https://github.com/spectra-org/theming/blob/master/crates/theming-service/src/portal), [`theming: nix/spectra.portal`](https://github.com/spectra-org/theming/blob/master/nix/spectra.portal), [`theming: README.md`](https://github.com/spectra-org/theming/blob/master/README.md).
- **Proposed fix:** theming's dir keeps the last mode (a state file inside its own dir, so inside the revert rules); a small D-Bus-activatable `spectra-theming portal` answers `color-scheme` and `accent-color` from it when `serve` is not running; `revert` removes the file and the activation.

## 18. Signal: expose the accessibility flag as a composable wrapper function
- **Status:** solved (2026-11-26, 105 addendum): `programs.spectra.vault.autofill.wrap`.
- **Details:** the vault's autofill wraps `chromiumApps` with `--force-renderer-accessibility` through a private `wrap` in [`vault: nix/home/autofill.nix`](https://github.com/spectra-org/vault/blob/master/nix/home/autofill.nix); only the list `wrapped` is exposed (read-only). Users who wrap apps themselves (Signal with `signal.withLoader`, nixcord's Vesktop) hand-roll the flag, as the `chromiumApps` text shows for vesktop.
- **Files:** [`vault: nix/home/autofill.nix`](https://github.com/spectra-org/vault/blob/master/nix/home/autofill.nix), `nix/check-hm-module.nix` (wrapper checks), [`vault: README.md`](https://github.com/spectra-org/vault/blob/master/README.md).
- **Proposed fix:** `programs.spectra.vault.autofill.wrap` (readOnly `functionTo package`, like `signal.withLoader`): the same `wrap`, identity while autofill is off; composes as `autofill.wrap (theming.signal.withLoader pkgs.signal-desktop)`; the `chromiumApps` example uses it for vesktop. A check next to the existing wrapper ones.

## 19. Stylix's switch writes dconf `color-scheme` over the dconf target
- **Status:** solved on `style-followups` (133), awaiting your test.
- **Details:** Stylix's gnome target (auto-enabled on Linux) sets `dconf.settings."org/gnome/desktop/interface".color-scheme` to "default" (polarity "either") or "prefer-dark"; Home Manager's `dconfSettings` writes it at every switch, so the dconf target's value was gone until the next mode change, and that pass then recorded "default" as your prior.
- **Files:** [`theming: nix/home/live.nix`](https://github.com/spectra-org/theming/blob/master/nix/home/live.nix), [`theming: crates/theming-service/src/engine/dconf.rs`](https://github.com/spectra-org/theming/blob/master/crates/theming-service/src/engine/dconf.rs) (`after_switch`), `cli.rs`.
- **Fix:** with `dconf` in `apps`, an activation step after `dconfSettings` runs `spectra-theming after-switch` with the values the switch declared; a key holding exactly that gets theming's value back, the prior kept. A no-op while theming is off.

## 20. Vesktop's splash colours are static
- **Status:** documented (133); the fix is in your configuration.
- **Details:** Vesktop reads `splashColor`/`splashBackground` from `~/.config/vesktop/settings.json` at start; with `splashTheming` its renderer records Discord's `--text-default`/`--background-base-lowest` (the vesktop target sets both) there on load and exit. nixcord links that file read-only, so the record fails and the static Stylix values from your Nix win. Theming never writes an app's settings (116 rule 1).
- **Files:** none here; your `modules/apps/messengers/discord.nix`.
- **Proposed fix:** drop `splashColor`/`splashBackground`, keep `splashTheming = true`, and make the file writable (nixcord copies Vencord's settings writable but links Vesktop's own; a small activation replacing the link with a copy). The splash then shows the last live theme at the next start.

## 21. Teams (Electron) ignores a live light/dark switch
- **Status:** solved on `live-scheme` (134), awaiting your test.
- **Details:** Electron (41, 43, 44 measured) never reads the settings portal on Linux: its "system" scheme is GTK 3's window colour at start (your gtk-3.0/gtk.css with theming's `@import`), so teams-for-linux followed the mode Spectra had when it started, never a live switch; 131–133 changed nothing there. teams-for-linux 2.29.0 follows only `nativeTheme`, and only with its own `appearance.followSystemTheme` (default false; Teams' in-app "follow OS theme" is deliberately not wired, #2662). Zen's open tabs do get live `prefers-color-scheme` change events (scheme.sh counts them); Outlook was its own "prefer dark"; a site that reads the scheme once at load changes on reload only. The `reduced-motion` 1/0 flip at a switch is the gtk portal's intended pulse (116).
- **Files:** [`theming: crates/theming-core/src/templates/teams.css`](https://github.com/spectra-org/theming/blob/master/crates/theming-core/src/templates/teams.css), `targets.rs`, [`theming: nix/home/wrappers.nix`](https://github.com/spectra-org/theming/blob/master/nix/home/wrappers.nix) (`teams.withLoader`), [`theming: tools/electron-theming-test/run.sh`](https://github.com/spectra-org/theming/blob/master/tools/electron-theming-test/run.sh) (the mode step), the theming repo's `app-teams` check.
- **Fix:** target `teams` (only the `spectra-mode` line) read by the Electron loader in teams-for-linux's archive, which sets `nativeTheme.themeSource` live. Your configuration: `"teams"` in `programs.spectra.theming.apps`, the package through `config.programs.spectra.theming.teams.withLoader`, and `appearance.followSystemTheme = true` in teams-for-linux's config.json.
