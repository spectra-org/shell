# 117 Boundaries that keep every part separable into its own repo
Status: accepted (you, 2026-11-24); built parts done (merged 2026-11-25: versioned theme.json, the architecture.rs checks); Nix build per unit later · Source: you (2026-11-24: "this whole project more and more smells like a multi repo thing; make sure it stays possible to separate it more in the long run") + inferred (the rules, the audit and the checks below)

**Decision (proposed):** no split now (one repo, one Cargo workspace, one flake stay: 109's single build is worth it). Instead every part is a **unit** that could move to its own repo by moving its folder and turning path dependencies into flake/git inputs, with no code change. The rules below say what a unit is; `crates/spectra/tests/architecture.rs` enforces what is cheap to check.

**Units:**
- **Spectra:** daemon, CLI, feature crates (`crates/*` minus the kits and the `*-client` crates' app knowledge), `shell/`.
- **Apps:** `apps/music`, `apps/calendar`, `apps/home`, `apps/vault`, and two new ones: `apps/browser` (the extension and its native host, 115) and `apps/theming` (the theme targets, 116).
- **Rust kits:** `crates/{rt,macros,secret,accounts,qsapp,build,servicekit}` and the new `crates/theme-file` (theme.json v1, 116).
- **QML kit:** today the files the apps link out of `shell/` (core Theme/ThemeFile/SessionEnv, the minimal design's Look, blocks, motion, AppWindow, SelectionRing, CalendarMenu, accounts, fonts).

**Rules:**
1. **One folder, one README, one package.** A unit lives in one subtree with a README (what it is, its protocol, its config) and its own flake output (`packages.<unit>`); its home-manager part sits in its subtree (`<unit>/nix/hm.nix`) and the top flake only composes them.
2. **Dependencies point one way:** unit → kits. Kits → kits only, and never name an app or a feature. Spectra → an app only through its `*-core` crate (model + protocol) and its QML packages. App → app: never in code; at run time over the other app's socket protocol (e.g. the browser host relays to the vault socket as raw lines; it does not link `vault-core`). Any exception is listed in architecture.rs on purpose.
3. **Every wire is versioned:** each socket says `version` in its `hello` (true for the daemon, music, calendar, home, vault); every shared file carries a `version` (theme.json does not yet; accounts.json does); the extension ↔ host messages too. A change that breaks a reader bumps it, readers accept their known versions and log the rest.
4. **Shared files are contracts, written by one owner:** theme.json (owner: the daemon's theme module; readers: the QML kit, apps, theming), each app's accounts.json (owner: that app). The schema lives in the owner's kit crate (`theme-file`), not in Spectra's core.
5. **QML crosses only at listed links** into the kit; never into `shell/modules/*` of another unit (true for music, calendar, home, vault).
6. **Config per unit:** its own file (`music.toml` …, with the `[section]` fallback in config.toml) and its generated Nix options under its own name.
7. **No unit reads another's state directory** except through a contract file of rule 4.

**Already true:** Rust deps of the four apps (only own subtree + kit) and of the kit (only kit), Spectra → apps only via core crates, QML links listed per app, no `Daemon` in app QML, versioned `hello` on every socket, own config file and own Nix package per app (`spectra-music`, `-calendar`, `-home`, `-vault`), own README per app, per-app Nix options files.

**Missing (to do, cheapest first):**
- **Checks (S, architecture.rs):** every unit has a README (kits have none today) and a `nix/package.nix`; no kit names an app or feature (`spectra-music`, `calendar` … as identifiers in kit sources; allow-list for docs); apps never depend on another app's crates (today only implied by the subtree rule); `apps/browser` and `apps/theming` join `APPS` (theming has no core crate Spectra needs: an entry with `None`); a `version` key in each contract file's writer (theme-file test).
- **theme.json v1 (S):** `version: 1`, schema in `crates/theme-file`, readers tolerant of unknown keys (116 phase 1).
- **hm modules per unit (M):** the apps' options and units live in the top `nix/hm-module.nix` and `nix/options/generated/` today; move each to `apps/<app>/nix/hm.nix` (generated options next to it), the top module imports them.
- **Protocol docs per unit (S):** `docs/protocol.md` holds every app's protocol; move each section to `apps/<app>/docs/protocol.md`, leave a pointer.
- **QML kit as its own tree (M, = 079 Q2):** `kit/qml/` (or `shell/kit/`) holding exactly what apps link, so the links point into one place that could become its own flake; today they point into `shell/designs/minimal/` and `shell/core/`.
- **Nix build per unit (M, later):** crane builds the whole workspace once (109); a separable unit also needs a build from its subtree + kits alone. Check only (a flake check that builds `spectra-music` from a filtered source), not the main path.
- **Cargo workspace inheritance:** crates use `edition.workspace`/`license.workspace`; harmless (a split inlines two lines), noted, no rule.

**Where new things go:** the browser extension is an app, `apps/browser/` (extension JS, the host crate, nix, README), not `extensions/`: it has a service side (the host) and the same rules as the other apps. The theme targets are an app too, `apps/theming/` (a small service `spectra-theming` that renders and reloads), with the contract in the kit (`crates/theme-file`), so the browser host, the apps and a non-Spectra user (matugen, Stylix only) can all read theme.json without the daemon.

**Flaws:** two more apps means two more processes and packages; "could move by moving the folder" stays a claim until one move is tried (a dry run: copy `apps/music` + kits into a scratch flake and build it, 079-sized work, not planned). Rule 2's "raw relay" for the browser host means the host can't type-check vault messages. The QML kit move touches every app's links at once.
**Open:** whether the QML kit's new home is `kit/` at the top (separable) or `shell/kit/` (closer to today); whether kits get version numbers now or only at a split; whether a split is wanted at all for the kits (one "spectra-kit" repo vs one per crate).

**Progress (branch `theming`):** theme.json carries `version` (kit `crates/theme-file`); `apps/theming` is an app in architecture.rs (subtree + kit only); a check that every app has README.md and nix/package.nix; theming's home-manager part lives in its own subtree (`apps/theming/nix/hm.nix`), the first unit to do so.
