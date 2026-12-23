# Spectra

A desktop shell for Hyprland, built on Quickshell with a small Rust daemon.

![The Spectra desktop](https://spectra-org.github.io/shots/catppuccin-macchiato/SceneDesktop-filled.webp)

## Features

- Bar, launcher, notifications with history, lock screen, idle, OSD, wallpapers.
- Screenshots, screen recording and a screen-share picker.
- Hides notifications and other private things while you share your screen.
- Goes quiet while a game is running and shows a game overlay instead.
- Optional apps for music, calendar, Home Assistant, passwords, files and [more](https://github.com/spectra-org).
- One TOML file or the Nix module; every feature can be turned off.

Pre-1.0: config can still change between minor versions (see `CHANGELOG.md`).

## Install

Needs Hyprland as a systemd session (UWSM or Home Manager's Hyprland module) and Home Manager with flakes. Stop any other bar or notification daemon first.

```nix
# flake.nix
inputs.spectra.url = "github:spectra-org/shell";

# home-manager
imports = [ inputs.spectra.homeManagerModules.default ];
programs.spectra.shell.enable = true;
programs.spectra.hyprland.enable = true; # optional: Spectra's binds
```

Loading the binds from `hyprland.lua` and the NixOS parts (DDC brightness, recording, passkeys) are on the [Get started](https://spectra-org.github.io/start/) page. A full example: [`docs/examples/home.nix`](docs/examples/home.nix).

## Usage

| Keys | Does |
| --- | --- |
| `Super + Space` | launcher |
| `Super + N` | notification history |
| `Super + Backspace` | lock |
| `Super + Shift + S` | screenshot |

`spectra status` shows the current modes, `spectra mode gaming on|off|auto` forces one.

## Configuration

Settings go in `programs.spectra.shell.settings` or `~/.config/spectra/config.toml`. Every option, with pictures: [spectra-org.github.io](https://spectra-org.github.io). The plain list is [`docs/options.md`](docs/options.md), binds and CLI per feature are in [`docs/running.md`](docs/running.md).

## Development

```sh
tools/dev --watch    # run the daemon and shell in your session, rebuild on change
nix develop -c cargo test --workspace
nix flake check
```

`CONTRIBUTING.md` has the rest. Coding agents read `AGENTS.md`.

## License

GPL-3.0-only. Code ported from [Caelestia](https://github.com/caelestia-dots) is in `CREDITS.md`, other third-party code in `THIRD_PARTY.md`.
