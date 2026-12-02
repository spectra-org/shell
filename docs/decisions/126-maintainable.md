# 126 Keeping it maintainable: the unit map, per-unit notes, tiers, stricter design alternatives
Status: accepted (1–4 built on `maintainability`); the alternatives rule accepted (you, 2026-11-25); no variant parked yet: you look at the candidates first · Source: you (2026-11-25: the repo "has grown so much that it's hard to keep track of and maintain"; 1 yes, 2 yes, 3 "yes, but stricter about designs and alternatives", 4 "I guess", 5 later; "I mostly use the defaults and have probably forgotten most of the other designs; there's no way to know if they're still stable or ever were"; theming targets get risk tiers; headless app tests in CI against the pinned versions) + inferred (the file shapes, every tier, the audit's recommendations, the rule's wording).

**Decision:**
1. **The unit map, `docs/units.md`, generated.** A unit is a folder: each app (`apps/<x>`), each crate in `crates/`, `shell/`, `nix/`. Its facts live in a small `unit.toml` beside its README (kind, tier, one line, main decisions, option roots, config file, a 3-line live test; optional `[[parts]]`). `tools/units/gen` renders the map from those plus the Cargo manifests, the flake's packages and the decisions index; `crates/spectra/tests/units_map.rs` fails when it is stale, when a unit lacks `unit.toml`/`README.md`/`AGENTS.md`, when a decision number is not in the index or an option root is not in `docs/options.md`. A pre-commit hook (`units-map-sync`) runs it when a feeding file is staged, and CI runs it in `workspace-tests` (its source is the whole tree).
2. **Per-unit notes.** Every unit has an `AGENTS.md` (rules, gotchas, live-test checklist) and a README. The unit-specific parts of the root `AGENTS.md` moved there; the root keeps general rules, layout pointers and safety, and tells agents to read the unit's `AGENTS.md` before working in it. The parked ideas ("Later") moved to `gaps.md`.
3. **Tiers.** `stable` (default or in your daily use, covered by tests), `experimental` (built, off by default or not yet checked live), `parked` (kept as mockup + decision, not in code). Per unit in `unit.toml`; per theming target in `apps/theming/unit.toml` `[[parts]]`, mirrored by `spectra_theming_core::risk` (a test keeps them equal) and shown by `spectra-theming status`: low risk = stable (kitty, tmux, btop, fish, starship (ANSI), gtk `@import`, Obsidian snippet, Prism theme file, Hyprland); medium = stable but breaks on app redesigns (Vesktop, Signal and Element CSS variables, Zen chrome CSS, Vimium selectors, nvim/Catppuccin internals, zen-web userstyles); high = **experimental** (the Zen privileged loader, the Electron loader in Signal's/Element's asar, the Prism source patch, the qutebrowser hook, the GTK portal nudge).
4. **Current state per unit:** each README has "How it works now", pointing to the decisions for history; superseded parts are marked in the decisions index (`… superseded by NNN`).
5. **Headless app tests in CI:** the theming and autofill tests that can run in the Nix sandbox against the flake-pinned apps become flake checks (`nix/flake/app-checks.nix`), kept out of pre-push: `app-signal` (~10 s), `app-element` (~30 s), `app-prism` (~2 min, builds Prism with the live-themes patch, so it also fails when the patch stops applying), `app-theming-hooks` (~35 s; real fish and lessc, which `workspace-tests` lacks and silently skips), `app-qutebrowser-autofill` (~1 min 45 s; `tools/vault-test/atspi.sh` now takes prebuilt binaries by env). Not wired: Zen's three tests (Zen is not in nixpkgs; the flake has no Zen input), tmux and qutebrowser theming (no test runs the real program yet).

**The variant audit (2026-11-25).** Every non-default look value, rendered with the gallery (filled; bar, launcher, workspaces, tray menu, lock, caelestia history in all three styles) and looked at. 63 values in 61 rows: **44 work, 1 broken, 16 untested** (no gallery page or not inspected). "Last touched" is between 2026-11-19 and 11-25 for all, so it says little. In use = set in your config.

| Key = value (label, decision) | Gallery | Status | Recommendation |
|---|---|---|---|
| look.style = outlined / flat (B, C; 048) | Bar, Launcher, Lock, TrayMenu | works | stable |
| look.font = inter / geist (048) | none | untested | keep (cheap) |
| bar.position = right; bar.corners = round / square (048, 055) | Bar | works | stable |
| bar.workspaces.look = numbers (WS1) | Workspaces | works | stable |
| bar.workspaces.look = numbers-merged / dots-merged (WS3, WS5) | Workspaces | works | experimental |
| bar.workspaces.special place = inline / swap, when = always (064) | Workspaces | works | stable |
| bar.tray look = divider, submenu = inline (050) | Tray, TrayMenu | works | stable |
| bar.tray menu_icons = tint / app, tint = accent (062, 119) | TrayIcons | works | stable |
| bar.tray tint = shade / primary / accent (119), tint = none (new, 126) | TrayIcons | works | stable (you, 2026-11-25: kept; `none` added: the icons exactly as the apps ship them); **`palette` removed** (you: "a worse version of spread"; a config with it gets an error naming `spread`) |
| bar.tray spread_by = app (119) | TrayIcons | works | experimental |
| bar.audio.look = output / volume (052) | AudioLooks | works | stable |
| bar.audio.look = outputs / bar (052) | AudioLooks | works | **park** |
| osd.look = discs / card (054) | Osd | works | stable |
| osd.look = bare / sliders (054) | Osd | works | **park** |
| osd.orientation = vertical / horizontal (048) | Osd | works | stable |
| launcher.look = filled (051) | Launcher | works | stable |
| launcher.position = top / center (051) | LauncherPlaces | works | stable |
| launcher.position = bar / corner (051) | LauncherPlaces2 | works | experimental |
| notifications.history look = caelestia (NC1; 061, 091) | HistoryCaelestia | works | stable |
| notifications.history look = cards / timeline / filters (NH1, H2, H3; 061) | History | works | **park** (older rounds; you: cards "not so cool") |
| notifications.history place = float (061; drawer in use) | History | works | stable |
| lock.layout = column (038, 093) | none | rendered on the review page | **removed** (you, 2026-11-25; split is the only layout; a config with `column` gets an error naming `split`) |
| lock.widgets = chips, with calendar.lock look = line / two / count, empty = text (067, 093) | CalendarLock (chips only) | untested / works | **park together** (only work as a set; leftovers from before LK3) |
| lock motion = push (LM3; 093) | none | untested | experimental |
| calendar.widget.look = bold / balanced (D2, D3; 067) | CalendarLooks | works | stable |
| calendar.widget.month = bars (MO1) | CalendarMonthBars | works | stable |
| calendar.widget.month = heat (MO2) | CalendarMonthHeat | works | **park** |
| calendar.widget.toggles = chips (CT1) | CalendarToggles | works | experimental |
| calendar.widget.shared_mark = marker / off (070) | CalendarShared | works | stable |
| *.widget.place = dock (DK1; 068; in use) | Dock | works | stable |
| *.widget.dock = card (DK2; 068) | Dock, DockBar | works | experimental |
| dock.separate = hairline / cards (068) | DockSeparate | works | stable |
| media.widget.look = cover / lyrics (073; app in use) | MediaLooks | works | stable |
| media.widget.switcher = header / tabs / chips (073; bubbles in use) | MediaSwitchers | works | stable |
| media.widget.switcher = dots / below / pill (073) | MediaSwitchers | works | **park** (seven switchers) |
| media.widget.spoken_bar = book / plain (086) | MediaSpoken | works | stable |
| media.widget.spoken_bar = marked / auto (086) | MediaSpoken | works (auto not alone) | **park** |
| weather.widget.look = hero / minimal (WW1, WW3; tiles in use) | WeatherLooks | works | stable |
| weather.widget.hours = columns / toggle (curve in use) | WeatherHours | works | stable |
| gaming.overlay place = strip (092) | GameStrip | works (strip_edge = bottom untested) | stable |
| **gaming.overlay place = card (092)** | none | **broken**: in the enum, "not built yet" | **remove from the enum** |
| gaming dock = stack (068) | none | untested | experimental |
| sharing.indicator.look = tab / none (SI3; 101) | ShareIndicator | works | stable |
| sharing.indicator.look = bar (SI4; 101) | ShareIndicator | works | **park** (a full red bar) |
| sharing.indicator.workspace_mark = tint / dot / none (101) | ShareIndicator | works | stable |
| sharing.picker sections (123) | SharePicker | works | stable |
| home.bar.look = glyph (HM2), home.widget.look = full (HD2) (088) | HomeBar, HomeWidget | works | stable |
| home.overview.place = drawer / panel (HO3, HO2; 088) | HomeOverview | works | drawer stable, panel experimental |
| music.place = float (MU2; 077) | MusicFloat | works | stable |
| music.place = drawer / dock / widget (MU1, MU3, MU4; 077) | none (frames) | untested | **park** |
| music.layout.nav = rail / bottom (NAV1, NAV4; 078) | MusicNav | works | stable |
| music.layout.nav = tabs (NAV3) | MusicNav | works | **park** |
| music.layout.now_playing = bar / bar+panel (PN2, PN3) | MusicPanel | works | stable |
| music.lyrics.look = full (LY2) | MusicLyrics | works | stable |
| music.lyrics.look = strip (LY3) | MusicLyrics | works | **park** |
| music.layout.discs = compact (DS2; 081) | MusicAlbum | works | stable |
| music.layout.edit = sheet (ED2) + the in-app look menu (078) | MusicEdit | works | **park** (click-to-configure, against the 2026-11-25 rule) |
| music.layout.library_switch = switch (SX1; 086) | MusicSpaces | works | stable |
| music.layout.panel_head = title (078) | none | untested | **park** |
| music.layout.spoken_panel = chapters+queue (086) | MusicSpokenSide | rendered, not inspected | experimental |
| music home looks grid / list / playlist-hero (078) | none | untested | experimental |
| theme.mode = light / dark (098) | none | untested | stable (cheap, Rust-tested) |
| theme.variant: the 8 values besides auto (098) | none | untested visually | park the never-mocked ones (fidelity, neutral, monochrome, rainbow, fruitsalad) |
| theming icons.style = tonal (IC1b; 124) | none | untested | experimental |

Doc mismatches found and fixed (the docs, the code was right): the media switcher default is `bubbles` (MS3, 097: you picked it after the live test), not PS1 `chips` (designs README row and the MediaSwitch gallery label fixed); weather `tiles` (WW2) is the default per 097, the designs README's "recommended WW1" was the mockup's recommendation before your pick. Also found: a bad `[gaming] games`/`not_games` pattern only failed at run time and stopped the daemon; now `validate()` (load, `spectra config check`) rejects it. A failed feature task still ends the daemon (deliberate and tested: tasks are anonymous and the Hyprland link is essential; systemd restarts it). The vault kept its own copy of servicekit's paths and launch; moved onto servicekit.

**The rule (accepted, you 2026-11-25; replaces "every other variant stays as a config option"):**
> Your pick is the default. Other variants stay as config options **only while each has a gallery page (or a probe) that renders it, it renders without errors, and it is in the unit map's tier list** (`stable` when used or cheap, `experimental` otherwise). A variant that breaks, loses its gallery page, or stays `experimental` untouched for two refactor rounds is **parked**: its code is removed, its mockup board and decision row stay, and bringing it back is a normal small task. A new variant comes with its gallery page in the same change. Never drop one you picked as default or use.

**Why:** with 36 units and ~60 alternative looks nobody can hold the repo in their head; the map, the per-unit notes and the tiers make the current state findable and checked, and the rule stops the number of untested looks from only growing.

**Flaws:** the map's facts are hand-written in `unit.toml` (only their links to decisions, options and packages are checked; `what`, `tier` and the live test can go stale); every unit tier is inferred; per-unit `AGENTS.md` files spread rules over ~37 files, so a general rule written into a unit by mistake is easy to miss; the audit rendered most pages in the filled style only and 16 values have no gallery page; theming risk is an estimate, not a measured breakage rate; the app checks add ~1.3 GB of downloads (Signal, Element, Electrons, JDKs) and a few minutes to CI after each nixpkgs bump; the highest-risk target (the Zen loader) has no CI check.
**Open:** qutebrowser with the vault's config.py hook: in the flake check the first AT-SPI probe sees `Other` instead of the autofocused password field (the watcher, the bubble and the fill pass; the check skips that one probe until it is understood); which candidates to park after you looked at them (the review page with the default beside each variant); whether parked code moves to a branch or only to git history; gallery pages for the untested values you keep; 5 (later).
