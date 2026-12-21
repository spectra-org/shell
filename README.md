# Spectra

A desktop shell for Hyprland, built on Quickshell with a Rust daemon. It notices what is on screen (a game, a screen share, music, notifications) and switches modes that change what the shell shows and does: while you share your screen, private things are hidden; while you play, the desktop goes quiet and a game overlay shows.

![The Spectra desktop](https://spectra-org.github.io/shots/catppuccin-macchiato/SceneDesktop-filled.webp)

It replaces these parts of a Hyprland desktop:

- the bar, with workspaces, tray, clock, audio, weather and media
- the app launcher (also commands, a calculator, power actions and wallpapers)
- the notification server, with a history panel and per-app rules
- the lock screen and idle handling
- the volume and brightness OSD, wallpapers, and the screen-share picker
- screenshots and screen recording

Everything is set in one TOML file or through the Nix module, and every feature can be turned off. Pre-1.0: config can still break between minor versions (`CHANGELOG.md` says when).

## Install

You need Hyprland started as a systemd session (UWSM or Home Manager's Hyprland module) and Home Manager with flakes. Stop any other bar or notification daemon first.

```nix
# flake.nix
inputs.spectra = {
  url = "github:spectra-org/shell";
  inputs.nixpkgs.follows = "nixpkgs";
};

# home-manager
imports = [ inputs.spectra.homeManagerModules.default ];
programs.spectra.shell.enable = true;
programs.spectra.hyprland.enable = true;  # optional: Spectra's binds in ~/.config/spectra/hyprland.lua
```

Append a tag to pin a release (`github:spectra-org/shell/v0.7.5`). Settings go under `programs.spectra.shell.settings`, or by hand in `~/.config/spectra/config.toml`.

The same module also carries the apps, each off until you enable it, for example `programs.spectra.music.enable = true`. The NixOS parts (brightness over DDC, recording, passkeys) are in `nixosModules.default`. A full example: `docs/examples/home.nix`.

## Docs

https://spectra-org.github.io has the setup, every setting with pictures, and the apps. In this repo: `docs/options.md` (every Nix option), `docs/running.md` (binds, keys and CLI per feature), `docs/protocol.md` (the daemon's socket), `docs/plugins/` (how to write a plugin) and `docs/decisions/` (why things are the way they are, for all Spectra repos).

## The other repos

The optional apps live in their own repos; all but home also work without the shell:

| Repo | What |
| --- | --- |
| [music](https://github.com/spectra-org/music) | Navidrome/Subsonic and Audiobookshelf player |
| [calendar](https://github.com/spectra-org/calendar) | CalDAV calendars (Nextcloud and others) |
| [home](https://github.com/spectra-org/home) | Home Assistant controls for the room you're in |
| [vault](https://github.com/spectra-org/vault) | Bitwarden-compatible password manager, unaudited |
| [theming](https://github.com/spectra-org/theming) | Makes other programs follow Spectra's colours |
| [kit](https://github.com/spectra-org/kit) | Code the shell and the apps share |

The shell uses each app only through its `*-core` crate and its QML, pinned by tag.

## Resource use

On the maintainer's desktop (16 cores, three monitors) all of Spectra together used about 3 % of one core and 0.8 GiB (PSS) over ten minutes; the daemon alone about 36 MiB. Numbers and method in decision 146; `tools/perf/measure` measures your own session.

## Develop

```sh
tools/dev            # build and run the daemon and the shell in your session
tools/dev --watch    # rebuild the daemon on change; QML reloads by itself
nix develop -c cargo test --workspace
nix flake check
```

`tools/workspace clone` and `tools/workspace link` put the other repos beside this one and build against them. `CONTRIBUTING.md` has the rest; coding agents read `AGENTS.md`.

## Licence

GPL-3.0-only (`LICENSE`). Code ported from [Caelestia](https://github.com/caelestia-dots) is listed in `CREDITS.md`; other third-party pieces in `THIRD_PARTY.md`.
