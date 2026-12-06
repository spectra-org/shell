# Changelog
## 0.10.0 - 2026-12-06

### Changes
- clock: the big clock, the lock's clock as a desktop widget (163) (c9a6120)

## 0.9.1 - 2026-12-06

### Changes
- demo: a step behind moves the rest of the story by its delay; only one step 5 s behind fails (151) (70a2318)
- dock: the docked calendar's lists fade into the section's colour (needs calendar's base); gallery: DockAgendaM (the agenda at M over weather) (682a2cb)
- nix, deps: calendar v0.4.1 (162 done) (c169235)
- nix: the sources test (160) gives stand-in trees from the repo, no store copies during eval (nix flake check --no-build failed on a fresh store) (61908b6)

## 0.9.0 - 2026-12-05

### Breaking
- calendar v0.4.0: the Year view is gone; `view = "year"` in a calendar toml opens Week, but the Nix option no longer accepts "year" (161)

### Changes
- nix: the modules build from the flake's inputs, so --override-input reaches them (160) (bf8d844)
- demo: the story waits for the autofill bubble, the launcher and the lock, and moves on by the wait (e0362af)
- gallery: calendar redesign pages (161: WW2, WA2, AM1, AA1, AD1, CA1 narrow); Year pages parked (1bcd43f)
- nix, deps: files v0.2.0, theming v0.5.5, calendar v0.4.0 (159, 160, 161 done) (5141d1e)

## 0.8.2 - 2026-12-04

### Changes
- demo: the windows check waits up to 30 s for the parts' windows (a slow runner mapped the music window late) (21eeed1)

## 0.8.1 - 2026-12-03

### Changes
- demo: the bubble pick waits up to 3 s for the autofill layer, then the fallback (a slow runner mapped it late and the recording stopped) (7831176)

## 0.8.0 - 2026-12-03

### Changes
- nix: docs-in-sync prints the difference when options.md is stale (3941994)
- nix: docs-in-sync ignores runs of blank lines (GitHub's runners render extra ones) (5132107)
- ci: a pushed tag becomes a GitHub Release (152); demo.yml called after a vX.Y.0 release (1c7ba0e)
- bar: the QML fallback's tray tint is spread, like the Rust default (119) (dfcbd0b)
- decisions: 154, docks and the bar launcher reach the screen edge (f9c3ed7)
- minimal: docks of cards from both corners and the bar launcher reach the screen edge (154) (c62e6ba)
- decisions: 154 done (e4a4574)
- gallery: stopped clocks, dock section props and workspace overrides for the scenes (876948a)
- gallery: a picture per value for the docs site's chips (457b043)
- weather: the services it talks to on the docs site, what each reads and sends (5eca35f)
- gallery: scenes of game mode, a screenshot and a brightness key for the docs site (07c88c3)
- decisions: 147 round 7 (1c25207)
- decisions: 147 round 7's mockup link (8a9526e)
- rules: rules list --json names the share items; the docs get the modes (147 round 7) (e940b34)
- gallery: the desk with no mode and in game mode for the docs site's mode switch (e7fe9e5)
- decisions: 147 round 7 picks built (R3, A1, T3, S2) (6ab0f7c)
- sharing, stats: the share marks and frames for given workspaces and monitors, the game panel's dock rule in Stats (e98fe47)
- gallery: pages set the daemon state (galleryState, galleryStates) and the services answer from it; a sharing render that shows a private fake text fails (396c215)
- gallery: close-ups framed so no element is cut at their edges (147 round 7) (bb4d7d6)
- gallery: the weather's docked shape tall enough that the panel shows running on (1aee948)
- decisions: 147 round 7 fixes: no cut-off pictures, the mode list's height, the pictures still missing (a9ed868)
- nix, cargo: the apps at music v0.4.3, calendar v0.3.3, home v0.3.3, theming v0.5.4, vault v0.4.5 (59bd13a)
- nix, spectra, tools: Files (153) at files v0.1.0: spectra-files-core and the flake input, files.toml in config schema|check and the generated options, the home module imports Files' module and the NixOS module its FileChooser portal, homeManagerModules/nixosModules.spectra-files, .#spectra-files, the docs' schemas and options, tools/workspace and tools/dev-apps know files; running.md entry (ba67ced)
- nix, cargo: files at v0.1.1 (its Nix options with icons at the top level) (01671ec)

## 0.7.5 - 2026-12-02

### Changes
- gallery: GALLERY_TIMEOUT, scaled with the pages in the docs build (the 120 s cut CI's renders short) (3566cae)

## 0.7.4 - 2026-12-02

### Changes
- First public release, split out of the Spectra monorepo (144, 145).
