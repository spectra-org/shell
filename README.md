# Spectra

A context-aware desktop shell for Hyprland. It notices what you are doing (a game on screen, a screen share, music playing, notifications) and switches **modes** that change what the shell shows and does. Looks are swappable **designs**; the built one is "minimal" (an LCARS design is planned as one more look, 002, 066). Around the shell sit optional apps that share its theme, each in its own repo: [music](https://github.com/spectra-org/music) (Subsonic, Audiobookshelf), [calendar](https://github.com/spectra-org/calendar) (CalDAV), [home](https://github.com/spectra-org/home) (Home Assistant), [vault](https://github.com/spectra-org/vault) (a Bitwarden-compatible vault with a browser extension) and [theming](https://github.com/spectra-org/theming) (other apps follow its colours live). What they share is the [kit](https://github.com/spectra-org/kit).

Everything is configured declaratively (TOML or Nix/home-manager); every feature is a module you can turn off.

**Status:** pre-1.0, daily-driven by its maintainer on NixOS with Hyprland. Expect breaking changes between minor versions (`CHANGELOG.md`). The vault is unaudited (its `SECURITY.md`).

## Screenshots
`nix develop -c tools/gallery/render.sh <outdir>` renders every piece off-screen into PNGs; `docs/designs/mockups/` holds the design boards.

## Install (Nix flake, home-manager)
```nix
# flake.nix inputs
spectra.url = "git+https://github.com/spectra-org/shell?ref=refs/tags/v0.7.4";

# home-manager
imports = [ inputs.spectra.homeManagerModules.default ];
programs.spectra.shell.enable = true;
```
`homeManagerModules.default` is the shell and every app (each off until enabled); the apps alone: `homeManagerModules.spectra-music` and so on, or each app's own flake. Every option: `docs/options.md`; an example: `docs/examples/home.nix`; NixOS parts: `nixosModules.default` (`nix/README.md`).

## Resource use
Measured 2026-12-01 (Spectra 0.6.2, a 16-core desktop CPU, AMD GPU, 3 monitors; decision 146). CPU is % of one core, averaged; "idle" means no input, no music, no notifications, not locked; the live run could not guarantee that (other apps were busy).

| | CPU | RSS | PSS | Wakeups/s |
|---|---|---|---|---|
| Live, 10 min: daemon | 1.5 % | 38 MiB | 36 MiB | ~2400 |
| Live: shell (qs, 273 threads) | 1.3 % | 748 MiB | 606 MiB | ~300 |
| Live: app services (music, calendar, home, vault, theming) | 0.3 % together | 117 MiB | 89 MiB (vault unreadable) | ~270 |
| Live: vault sheets (qs), browser host | 0.0 % | 174 MiB | 64 MiB | ~2 |
| **Live, all of Spectra** | **3.1 %** | **1.1 GiB** | **0.8 GiB** | |
| Sandbox, 5 min: daemon + services, no Wayland | 0.07 % (daemon 0.02 %) | 59 MiB (daemon 21) | 39 MiB + vault | ~90 (daemon 25) |
| Sandbox: + shell on headless sway (software rendering, 1 output) | 0.19 % (qs 0.12 %) | 229 MiB (qs 170) | 186 MiB + vault | ~170 (qs 81) |

Reproduce: `tools/perf/measure --minutes 10` (read-only, samples your running session's Spectra processes, writes JSON to `$XDG_STATE_HOME/spectra/perf/`), and `nix develop -c tools/perf/baseline [--shell] --minutes 5` after `cargo build --release --workspace --bins` (the daemon and its services alone in `tools/sandbox`).

The live daemon's ~2400 wakeups/s were a `pw-dump` run every second after a screencast stop with no stream left, read from a pipe in ~30-byte pieces (fixed after 0.7.2; 146). `tools/perf/baseline --load share-stop` reproduces it: daemon 929 → 30 wakeups/s, 0.53 → 0.03 % CPU. `SPECTRA_DEBUG_WAKES=1` logs the daemon's wakes per source (docs/running.md).

## Develop
`tools/dev` builds and runs the daemon and the shell in your session (stop any other desktop shell first); `tools/dev --watch` rebuilds on change. The app services (music, calendar, home, vault, theming) come from their repos: with `tools/workspace clone` and `tools/workspace link` from the checkouts beside this one (built in their own dev shells, rebuilt by `--watch`), else from this flake's inputs at the tags `flake.lock` pins. `tools/dev-apps` does that part; `CONTRIBUTING.md` has the rest.

## Docs
- `docs/running.md`: binds, keys, CLIs per feature. `docs/protocol.md`: the daemon's socket protocol.
- `docs/decisions/`: why things are the way they are, for every Spectra repo (`README.md` is the index).
- `CONTRIBUTING.md`, `SECURITY.md`; coding agents: `AGENTS.md`.

## Licence
GPL-3.0-only (`LICENSE`). Third-party pieces: `THIRD_PARTY.md`; code ported from Caelestia: `CREDITS.md`.
