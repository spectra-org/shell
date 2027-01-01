# Decisions

One decision per file. Short. If it needs more than a screen, split it.

## Status
- `proposed` — written down, not confirmed by you
- `accepted` — you said yes
- `rejected` — kept so we don't re-argue it
- `open` — needs your input, no default
- `deferred` — decided later on purpose; nothing may depend on it
- `researching` — checking whether it is possible at all; nothing designed or built
- `done` — built and checked
- `… superseded by NNN` — after the status: a later decision replaced that part; read the newer one for how it works now (each unit's README has the current state)

## Source
- `you` — your own words
- `inferred` — Claude's reading, needs checking

## Index
| # | Decision | Status |
|---|----------|--------|
| 001 | [Platform: Hyprland + Quickshell (+ Rust daemon)](001-platform.md) | done |
| 002 | [LCARS = one design](002-look.md) | accepted |
| 003 | [Keyboard-first](003-keyboard-first.md) | done |
| 004 | [Screen space: bar placement](004-screen-space.md) | deferred |
| 005 | [Replaces Caelestia](005-caelestia.md) | accepted |
| 006 | [Context-aware: react to what's happening](006-context-aware.md) | accepted |
| 007 | [Where automations live: Rust daemon+CLI](007-automation-home.md) | accepted |
| 008 | [Detecting "game": on screen; method in 057](008-detect-game.md) | done; method superseded by 057 |
| 009 | [Detecting screen share: Hyprland screencast event](009-detect-screenshare.md) | done |
| 010 | [Screen-share privacy](010-screenshare-privacy.md) | accepted |
| 011 | [Alert = semantic state, look per design](011-red-alert-only.md) | proposed |
| 012 | [Feature list: tier 1 + 2](012-features.md) | accepted |
| 013 | [Existing code: dropped](013-drop-existing-code.md) | accepted |
| 014 | [License: GPL-3.0](014-license.md) | accepted |
| 015 | [Switchover: end goal, no rush](015-switchover.md) | accepted |
| 016 | [Portability: Hyprland now, contained](016-portability.md) | accepted |
| 017 | [IPC: Unix socket + JSON lines](017-shell-daemon-ipc.md) | accepted |
| 018 | [Packaging: home-manager first](018-packaging.md) | done |
| 019 | [Theming: roles + swappable themes](019-theming.md) | done |
| 020 | [Reactions catalog + modes](020-reactions.md) | open (catalog); modes and conflicts decided in 127 |
| 021 | [Core + swappable designs](021-designs.md) | accepted |
| 022 | [Plugins](022-plugins.md) | rejected; reopened by 184 (accepted) |
| 023 | [Feature modules (modular monolith)](023-modules.md) | accepted |
| 024 | [First milestone: thin path](024-first-milestone.md) | done |
| 025 | [Monitor roles: main, comms, media](025-monitor-roles.md) | done |
| 026 | [Notification server: daemon](026-notification-server.md) | done |
| 027 | [Notification history: Caelestia + per-app rules](027-notification-history.md) | accepted (rules built; "make a rule" open); looks superseded by 061, 091 |
| 028 | [GPU for stats: most VRAM](028-gpu-selection.md) | done |
| 029 | [SHARING mode + indicator (2a)](029-sharing-mode.md) | done; strip superseded by 101 |
| 030 | [Hide shell UI from screen shares](030-hide-from-share.md) | proposed |
| 031 | [Autostart: home-manager module](031-autostart-module.md) | done |
| 032 | [Monitor roles in the daemon](032-monitor-roles-in-state.md) | done |
| 033 | [Notifications part 1: server, popups, history](033-notifications-2b1.md) | done |
| 034 | [Notifications part 2: panel, rules, images](034-notifications-2b2.md) | done |
| 035 | [Launcher: apps, fuzzy + frequency](035-launcher.md) | done |
| 036 | [Bar: minimal design, all monitors, configurable](036-bar.md) | done; tray menu superseded by 050, audio by 052 |
| 037 | [Wallpaper: per monitor, picker, modes, rotation](037-wallpaper.md) | done |
| 038 | [Lockscreen: session lock, modular, PAM + keyring](038-lockscreen.md) | done; layout superseded by 093 |
| 039 | [Idle: off, timer or context](039-idle.md) | done |
| 040 | [Lock at session start](040-lock-at-start.md) | done |
| 041 | [OSD: volume, brightness, mic](041-osd.md) | done; look superseded by 054 |
| 042 | [Media: player, panel, desktop widget](042-media.md) | done (panel removed 2026-11-23); widget superseded by 073, 097 |
| 043 | [Weather: Open-Meteo, widget, lock, bar (panel removed 2026-11-23)](043-weather.md) | done |
| 044 | [Screenshot and recording: Caelestia's tools](044-screenshot-record.md) | done |
| 045 | [Icon theme: follow GTK, like Caelestia](045-icon-theme.md) | done |
| 046 | [Lock and unlock animation](046-lock-animation.md) | done; motion superseded by 093 |
| 047 | [Theme: colour roles, one scheme](047-theme-roles.md) | done |
| 048 | [Minimal design: styles, variants, placement](048-minimal-look.md) | done (step 1); steps 2 and 3 open |
| 049 | [Privacy chips: share, microphone, camera](049-privacy-chips.md) | done (PR1 2026-11-27; round 2 PC2 merged 2026-11-29) |
| 050 | [Tray: Caelestia-style groups and hover popouts](050-tray-popouts.md) | done |
| 051 | [Launcher: Caelestia look, where it opens](051-launcher-look.md) | done; `bar` at the top edge amended by 154 |
| 052 | [Bar audio: output indicator and switch](052-bar-audio-output.md) | done |
| 053 | [Caelestia's shortcuts as a second name](053-caelestia-shortcuts.md) | done; `launcherInterrupt` amended by 140 |
| 054 | [OSD: rings, no oval pill](054-osd-rings.md) | done; always-mapped window superseded by 148 |
| 055 | [Bar corners rounded into the screen](055-bar-corners.md) | done |
| 056 | [Desktop widgets move to where they are seen](056-widgets-follow.md) | done; amended by 063, 183 |
| 057 | [Game detection that finds games by itself](057-game-detection.md) | done |
| 058 | [One command starts daemon and shell](058-one-command.md) | done |
| 059 | [Hot reload: config and dev](059-hot-reload.md) | done |
| 060 | [Game mode panel slides in, flush with the edge](060-stats-slide.md) | done; superseded by 092, always-mapped window by 148 |
| 061 | [Notification history: three looks, do not disturb](061-history-looks.md) | done; default look superseded by 091, always-mapped drawer by 148 |
| 062 | [Tray: theme the menu icons and the bar icons](062-tray-icon-theme.md) | done |
| 063 | [Desktop widgets: none free, stay where they are](063-widgets-stay.md) | done; amended by 183 |
| 064 | [Bar: special workspaces as glyphs, every idea combinable](064-special-workspaces.md) | done |
| 065 | [Bar popouts join the screen edge instead of a gap](065-popout-edge.md) | done |
| 066 | [The project is called Spectra](066-name-spectra.md) | done |
| 067 | [Calendar: CalDAV accounts, desktop widget, lock screen entry](067-calendar.md) | done; service and window superseded by 090, 103 |
| 068 | [Desktop widgets can dock: part of the frame, by choice](068-docked-widgets.md) | done; dock windows on every screen superseded by 148; cards amended by 154 |
| 069 | [Calendar: add, edit, delete in the shell; the calendars sheet](069-calendar-edit.md) | done |
| 070 | [Shared calendars carry a share mark](070-shared-calendars.md) | done |
| 071 | [Async runtime: smol instead of tokio](071-smol-runtime.md) | done |
| 072 | [Music: an own Subsonic player for Navidrome](072-music.md) | done; process model superseded by 075, 082, 083 |
| 073 | [Media widget: steady height, switch between players](073-media-switch.md) | done |
| 074 | [Music: a local library cache, like Symfonium](074-music-cache.md) | done |
| 075 | [Music: the player runs in its own process](075-music-player-process.md) | done; `spectra player` superseded by 083 |
| 076 | [Music: lyrics](076-music-lyrics.md) | done |
| 077 | [Panels as real app windows (like Caelestia's settings)](077-app-windows.md) | done |
| 078 | [Music: a modular app, layouts you arrange live](078-music-app-layout.md) | done; addendum panel title and spoken panel (`panel_head`, `spoken_panel`) done |
| 079 | [Modular architecture: features fully on their own, designs that inherit](079-modular-architecture.md) | accepted (phased in 112) |
| 080 | [Rebuilds don't interrupt: the player and qs survive daemon restarts](080-dev-restarts-keep-playing.md) | done |
| 081 | [Music: search history, search inside pages, singles and EPs apart](081-music-search-artist.md) | done |
| 082 | [Music: the app window runs in its own process](082-music-app-process.md) | done |
| 083 | [Music: a standalone app that works with or without the shell](083-music-standalone.md) | done |
| 084 | [Music app: keyboard actions](084-music-keys.md) | done |
| 085 | [Music: autoplay and instant mixes](085-music-autoplay.md) | done |
| 086 | [Music: several providers at once, and media kinds beyond music](086-music-providers.md) | done (phase 3 later); addendum podcast order and continue listening done; addendum series order (rounds 1, 2) done; addendum smart rewind and following the provider's progress done, audiobook widget AW1 picked and built (spoken_bar) |
| 087 | [Calendar: Agenda is the default view](087-calendar-agenda-default.md) | done |
| 088 | [Home Assistant: the room the computer is in](088-home-assistant.md) | done |
| 089 | [Music app: scrolling](089-music-scrolling.md) | done |
| 090 | [Calendar: its own app, like music and home](090-calendar-app.md) | done |
| 091 | [Notification history: redo (outside click, one scroll everywhere, a new look)](091-notification-history-redo.md) | done |
| 092 | [Game overlay redo: sessions, FPS, a new panel](092-game-overlay-redo.md) | done |
| 093 | [Lockscreen redo: motion (LM1 blur, LM3 push), LE3 cards, LK3 layout](093-lockscreen-redo.md) | done (motion, LE3, LK3) |
| 094 | [Unknown entries are left out, not fatal](094-lenient-entries.md) | done |
| 095 | [Launcher modes: commands, power, wallpapers, calculator](095-launcher-modes.md) | done; round 6 (one picker: the `>wall` mode, no picker window) built on one-picker |
| 096 | [Fast start: no empty desktop while the shell waits for the daemon](096-fast-start.md) | done |
| 097 | [Widgets redo: weather and media, docked and floating](097-widgets-redo.md) | done |
| 098 | [Dynamic scheme: colours from the wallpaper](098-dynamic-scheme.md) | done |
| 099 | [Quiet log: the runtime warnings of a normal session](099-quiet-log.md) | done |
| 100 | [Music: accounts and sync manager](100-music-accounts.md) | done; storage superseded by 106 |
| 101 | [Share indicator: a chip in the bar instead of the strip](101-share-indicator.md) | done |
| 102 | [Spectra's own windows get their own glyphs](102-own-window-glyphs.md) | done |
| 103 | [Calendar: a real window, like the music app](103-calendar-window.md) | done |
| 104 | [A click on a notification takes you to it](104-notification-click.md) | done |
| 105 | [Vault: password-manager app (Bitwarden first)](105-vault.md) | done (merged 2026-11-24; fixes and account scopes merged 2026-11-25) |
| 106 | [Accounts live in the app: one accounts kit for every app](106-accounts-kit.md) | done |
| 107 | [Nix and home-manager first-class: typed options generated from the Rust config](107-nix-first-class.md) | done |
| 108 | [Updates take effect: stale services and app windows are replaced](108-stale-builds.md) | done (addendum 2026-11-24: switch stopped the music, on music-switch) |
| 109 | [Build speed: one build for build and test, less debug info, mold, one Nix build](109-build-speed.md) | done (round 2, crane: merged 2026-11-24) |
| 110 | [Dev tooling: flake-parts, direnv, treefmt, prek hooks, Forgejo CI](110-dev-tooling.md) | done; addendum 2's format files superseded by addendum 3 |
| 111 | [Keyring: never prompt on a read; wait for the unlock](111-keyring-wait.md) | done |
| 112 | [Refactor: 079 in phases, starting with the service kit](112-refactor.md) | phases 1–4 done, later accepted; continued in 118 |
| 113 | [Accounts steps: keys, focus and auto-advance](113-accounts-flow-keys.md) | done |
| 114 | [Vault: which accounts each app sees](114-vault-app-scopes.md) | done |
| 115 | [Vault: our own browser extension, talking to spectra-vault](115-vault-browser-extension.md) (its vault module; the extension in apps/browser, modular inside) | done (first slice; AMO signing later) |
| 116 | [Live app theming: theme targets, Stylix includes, Zen live, fully revertable](116-live-app-theming.md) | done (all slices and addenda merged 2026-11-25; qutebrowser (config.py hook) too); Zen light-mode addendum (`zen-light-2`, 2026-11-26) awaiting your test; rule 1 amended by 132 (the dconf target's two keys) |
| 117 | [Boundaries that keep every part separable into its own repo](117-multi-repo-boundaries.md) | accepted; built parts done; "no split now" superseded by 144 |
| 118 | [Refactor round 2: features register themselves, then units](118-refactor-round-2.md) | round 2 done (phases 5–7, CLI split; merged 2026-11-25); phases 8–11 = round 3 |
| 119 | [Tray: icons in the theme's primary, stable group entries, groups set by hand](119-tray-tint-primary.md) | done (spread tint by hue the default; "Move to group" off by default) |
| 120 | [Runtime choices: remembered in state, config as defaults](120-runtime-choices.md) | done ("Show on" and the picker chips off by default) |
| 121 | [Runtime choices: the home area and the fill key's hint](121-runtime-home-area-fill-key.md) | done |
| 122 | [Scheme from several wallpapers](122-multi-wallpaper-scheme.md) | done (default `wallpapers = "main"`; "all" an option) |
| 123 | [Own screen-share picker (xdph custom picker)](123-share-picker.md) | done (SP1) |
| 124 | [App icons in the theme's colours](124-themed-app-icons.md) | done (IC1a default, IC1b option); the fixed icon list superseded by 187 |
| 125 | [Refactor round 3: fewer lines, features own their parts, units stand alone](125-refactor-round-3.md) | done (round 3: −1144 lines without Markdown; branches refactor-3, -3b, -3c, -3d) |
| 126 | [Keeping it maintainable: the unit map, per-unit notes, tiers, stricter design alternatives](126-maintainable.md) | accepted (1–4 built; the variant rule accepted, nothing parked yet) |
| 127 | [Reactions: rules, triggers, actions, user modes](127-reactions-rules.md) | accepted; phases 1, 3 and parts of 2 and 4 built on `reactions` |
| 128 | [Wallpaper sets](128-wallpaper-sets.md) | accepted, built on wallpaper-sets (WSET1 + WSAVE2; 127 wiring waits for reactions) |
| 129 | [Versions and releases](129-versions-releases.md) | accepted (slice built: tools/release, per-unit 0.2.0, Nix versions) |
| 130 | [Sharing privacy: one place, quick control](130-share-privacy-control.md) | accepted (PV1 + PB1; building) |
| 131 | [Style unification: Stylix as the base only (config side)](131-style-unification-config.md) | done (merged 2026-11-27) |
| 132 | [Live light/dark beyond GTK 4: dconf keys, icon variants, the portal without the service](132-style-unification-live.md) | done (merged 2026-11-27) |
| 133 | [Style follow-ups: Kvantum, dconf after a switch, Dark Reader, Vesktop's splash, qutebrowser](133-style-followups.md) | done (merged 2026-11-27) |
| 134 | [Electron apps' light/dark (Teams), and what a live switch reaches](134-electron-light-dark.md) | done (merged 2026-11-27) |
| 135 | [Sites that change light/dark only on reload (YouTube)](135-site-light-dark.md) | done: a documented limit (B, the reload list, rejected) |
| 136 | [Reaction schedules: time slots, sun times, random values](136-reaction-schedules.md) | done (merged 2026-11-27, spectra 0.3.0) |
| 137 | [Tray groups by desktop category](137-tray-categories.md) | done (merged 2026-11-27, spectra 0.3.0) |
| 138 | [Share picker: Workspaces grouped by monitor](138-picker-by-monitor.md) | done (merged 2026-11-27, spectra 0.3.0); addendum Windows too: built, live test open |
| 139 | [App icon redesign: IR4, bold two-tone glyphs on the tile](139-app-icon-redesign.md) | done (merged 2026-11-27; IR4) |
| 140 | [SUPER tap opens the launcher](140-super-tap-launcher.md) | done (merged 2026-11-29); amends 053 (`caelestia:launcherInterrupt` now interrupts) |
| 141 | [App search matches descriptions and keywords](141-app-search-keywords.md) | done (merged 2026-11-30) |
| 142 | [Nix module layout: one file per option subtree, full and partial imports](142-nix-module-layout.md) | done; option names amended by 143 |
| 143 | [Nix option shape: `shell`, `advanced`, NixOS without `system`](143-nix-option-shape.md) | done |
| 144 | [Open-source release: the `spectra-org` org with grouped repos](144-open-source-org.md) | accepted; phases 1–3 done, publish on hold (you); phase 4: 150 |
| 145 | [The split: an export script, cross-repo pins and the dev workspace](145-export.md) | accepted (you, 2026-12-01: "fix the gaps now") |
| 146 | [Performance budget: measured idle cost, a repeatable tool, budgets](146-performance-budget.md) | done |
| 147 | [User docs site: Zola, generated from code, in Spectra's colours](147-user-docs-site.md) | done (DS3 + DS1 showcase; round 2: DS1 navigation, Overview scenes, Apps matrix (DS4); round 5: SP2 settings, SW3 switch; versioned docs (gh-pages, picker VP1–VP3 to pick); `spectra-org.github.io`; round 6: every chip changes the picture, checked; round 7: one header control size, pictures for gaming, stats, screenshots, brightness, the Nix options and the services on their pages; picked R3 mode switch, A1 steppers with footprints, T3 theming under Configure, S2 neutral palette (built on `docs-round7`); round 7 fixes: no cut-off elements in the pictures, the mode list sized to the picked mode) |
| 148 | [Shell memory: fewer mapped windows, cheaper GPU contexts](148-shell-windows-memory.md) | done (phases 1, 2; phase 3 open) |
| 149 | [Demo video: recorded from code in a sandbox](149-demo-video.md) | done; publishing superseded by 151 |
| 150 | [The publish: order, the owner's script, the monorepo after](150-publish.md) | accepted (tooling merged; you run the publish) |
| 151 | [Demo video: recorded by CI on bigger releases](151-demo-video-on-release.md) | done (workflows untested until a real release); trigger superseded by 152 |
| 152 | [Releases from tags: a pushed tag becomes a GitHub Release](152-releases-from-tags.md) | accepted (built; runs only on GitHub) |
| 153 | [Files: a file manager app that works like yazi](153-files-app.md) | accepted (FM1; phase 1 built in the files repo, unpublished: the window, the FileChooser portal; mouse support on files `mouse`; phase 2 round 1 on files `shell-cmds`: shell commands, bulk rename and create, spot, the trash view, portal choices; undo and redo (u, Ctrl+r) on files `undo`; round 2: blur without the shell, list overlays move like the main view, every preview type, owner and group; released as files v0.1.0, in the shell from 0.8.0: the modules, the options and `config check`) |
| 154 | [Docks and the bar launcher reach the screen edge](154-edge-gaps.md) | done; amends 068 (cards), 051 (LP4) |
| 155 | [Files round 2: the look and sizes, places and devices, network](155-files-round-2.md) | accepted (FR looks rejected, FM1 stays; PL3; network over GVfs, every practical backend; Nautilus's password choices); round 3 built (drives at once, notifications, pins and hiding as state, root over ssh with sudo, previews not rendered during a share) |
| 156 | [Files for mouse and touch users](156-files-mouse-touch.md) | accepted (MS1 header toolbar, picked; the parent column hides below 880 px, Settings a read-only page; MS2–MS4 not built; the Places button opens Places, its popup on a right click) |
| 157 | [Files: sort per folder, Downloads newest first, date groups](157-files-sort-per-folder.md) | done (DG2; runtime sorts kept per folder in state, "Back to this folder's default"; groups on only in Downloads by default; in files master) |
| 158 | [Files: the file chooser, round 2 (the file to save is a row)](158-files-picker-round-2.md) | done (PS4 + PO3, keyboard only; you); files v0.2.0, tested by you 2026-12-04 |
| 159 | [Files app icon: FI1, a folder in the icon family](159-files-icon.md) | done (FI1, you 2026-12-04); files v0.2.0, theming v0.5.5 |
| 160 | [Nix: the flake's modules build from its inputs (overrides reach them)](160-nix-modules-take-the-flake-inputs.md) | done (bugfix; you hit it); shell v0.9.0 |
| 161 | [Calendar: redesign of the widget, the docked calendar and the window](161-calendar-redesign.md) | done (calendar v0.4.0; CA1, WW2, WM1, WA2, AM1, AA1, AD1; Year dropped (parked)) |
| 162 | [Calendar: the agenda's rows (widget and dock)](162-calendar-agenda-rows.md) | done (AR1, the v0.3.3 pills; calendar v0.4.1) |
| 163 | [Big clock: the lock's clock on an unoccupied monitor](163-big-clock.md) | done (you: BC3 + BH1 with follow, busy); shell v0.10.0; changed 2026-12-09: still by default, at the lock's clock place, never moves with the dock |
| 166 | [Laptops: battery, power profiles, idle, radios, lid, backlight, gestures, docking, density](166-laptop.md) | accepted, rounds 1–3 and the leftovers built (laptop, laptop-rest), live test pending; picked BB1, PP1, BW1, ID1, NW3, BT1, AP1, BO1 + KB, DS2 (experiment), critical: warn + reactions, DK2, TP1 + NA1 + GS2 to try; AP1 amended by 177 (RA2) |
| 167 | [Docks retract instead of taking a column of the screen](167-dock-retract.md) | accepted, built on dock-retract, live test pending (DH1, spectra:dock bind (SUPER + W; the hm module: SUPER + ALT + W), stays open reserving its column) |
| 164 | [Files: an editable path bar, and pasting into every input](164-files-path-bar.md) | accepted (you: "go build what you said"); built on files `path-bar`, live test pending |
| 165 | [Files: archives, "Extract here" as yazi](165-files-archives.md) | accepted (built on files `archives`, live test pending) |
| 168 | [Lock screen on small screens](168-lock-small-screens.md) | accepted: the full drawer, smaller (LS1–LS5 rejected); built on lock-small, renders pending your look |
| 163 | [Big clock: the lock's clock on an unoccupied monitor](163-big-clock.md) | done (you: BC3 + BH1 with follow, busy); shell v0.10.0 |
| 169 | [Apps started by Spectra run in their own systemd scope](169-app-scopes.md) | accepted (bugfix; built on branch `app-scope`) |
| 170 | [Phone: a Spectra app over KDE Connect](170-phone.md) (renamed connect, 175) | accepted (you: "go build it"); looks pending (mockup Phone) |
| 171 | [Fingerprint (fprintd): the lock, the vault, enrolling](171-fingerprint.md) | accepted; FL1 KR1, FE1 FH1, FV2 picked; lock and enrolling built (branches); the enrolling window superseded by 178 (Settings › Fingerprints) |
| 172 | [Polkit agent: Spectra's own authentication dialog](172-polkit-agent.md) | accepted (PA1; FO1 inferred), built on `polkit` |
| 173 | [Welcome: the first login after an install (vault first, autostart after the sign-ins)](173-welcome.md) | accepted (WL1 with WV1, VS1, VA1, AS1 + AS2, CK1; KB2 dropped); WV1 built on wv1; a normal window, honest checks (2026-12-21) on welcome-fix |
| 175 | [Connect: the phone app renamed, one bar entry, a menu and a window](175-connect.md) | accepted (you: the name "connect", one entry + "a more proper menu + window"; round 1's per-device entries not picked); supersedes 170's names, PP1, PS1, PL2's one row; looks: CE2, CM2, CW1; built on connect-menu (CE1 kept as look = "main"), not merged |
| 174 | [Nextcloud: one shared account, folder sync (nextcloudcmd), Files emblems and menu, the account in Places](174-nextcloud.md) | accepted (SE1 nextcloudcmd, NB1, NF1 + submenu, NA1, NA2, NP1, NC; never opens a browser by itself) |
| 176 | [Lock: the devices and battery entry, LD3 Devices card (default) and LD1 Power card](176-lock-power.md) | accepted (LD1, then LD3 as default, you, 2026-12-10); supersedes 175's lock rows (PL2); built on try |
| 177 | [Radios: glyphs never vanish, one shared airplane block (RA2)](177-radios-ra2.md) | accepted (RA2, you, 2026-12-11); amends 166 AP1; built on try |
| 178 | [Settings window: grouped rail with search, embedded accounts (SE2 + AE)](178-settings.md) | done (you, 2026-12-11; merged 2026-12-13); replaces 171's fingerprint window |
| 179 | [The apps on another desktop: Files with what runs there, the desktop's colours](179-apps-on-other-desktops.md) | done (you, 2026-12-12; merged 2026-12-13) |
| 180 | [Nextcloud: skip subfolders from the app (choose what to sync), not in config](180-nextcloud-skip-folders.md) | done (you, 2026-12-12; merged 2026-12-13) |
| 182 | [Display settings: an nwg-displays-like page (DS1), tried live with a 15 s way back (CF1), kept in Spectra's state; profiles per monitor set, windows rescued on unplug (per-monitor workspaces: into the same slot), Super+P (QP1); domain behind ports](182-display-settings.md) | accepted |
| 183 | [Desktop widgets: steady placement (a moved widget stays while free, no pushing, 500 ms settle after a drag, one slide per change), an expanded calendar that lets go (no grab while only expanded)](183-widgets-steady.md) | accepted (fix of a second user's reports, 2026-12-21) |
| 184 | [Plugins: command modules (Waybar-like) first, then QML plugins in fixed slots (bar item, popout, widget), process plugins later; the active workspace's windows built in](184-plugins.md) | done: PG3, PW1, PE2 + Settings, one notification; tier 3 over stdio (docs/plugins/protocol.md); the tiers superseded 2026-12-22 by one kind of plugin: a program, a look or both |
| 185 | [Plugin places: launcher commands (PX), a plugin window (PY), a settings section from a declared schema (PZ, PT)](185-plugin-places.md) | done: PX3, PY1, PZ1, PT1 (labels were PL, PW, PS, ED) |
| 186 | [Shared DAV code: `spectra-dav` in the kit (transport, discovery, writes, the fake server), CalDAV and CardDAV on it](186-shared-dav.md) | accepted (phase 1 built on kit `dav`, calendar `dav`) |
| 187 | [App icons: one template per app, in the app; theming finds it](187-app-icon-templates.md) | accepted (built on branches `icon-templates`; the template path amended on `icon-path`, 2026-12-23) |
| 188 | [Shared file chooser: `spectra-portal` in the kit (the FileChooser client, the fake portal), Connect and Mail on it](188-shared-portal.md) | accepted (built on kit `portal`, connect `portal`, mail `portal`) |
| 189 | [German and English: a kit `Tr` lookup over JSON catalogs, English text as key, Rust sends keys](189-i18n.md) | proposed (low priority) |
| 191 | [Live theming for search.nixos.org: the Catppuccin `nixos-search` style plus Spectra's leftovers rules, like Proton Mail (116)](191-nixos-search-theming.md) | done |
| 192 | [The lock at boot and after a wake: there at once, whole (the shell locks first from the state cache, `lock_at_once` for sleep and start, `locked` after the lock-in, faster finger re-arm)](192-lock-wake.md) | done |
| 193 | [The lock's finger counts only a fresh touch after a lock or a wake (a power-button reader's kept press after a hibernate)](193-lock-fresh-finger.md) | done |
| 194 | [A cursor theme in the scheme's colours, live (CU2 recolour in theming, `hyprctl setcursor` + dconf; CK1-CK3)](194-cursor-theme.md) | accepted (CU2, CK1, Catppuccin shapes); built on theming `cursor-theme`, live test pending |
| 195 | [Spectra as a graph of nodes over one router (backends, services, hosts, components; contracts; static Rust + own-process user nodes + QML), reached gradually](195-node-graph.md) | accepted (direction; first step 196 done) |
| 196 | [Router v2: nodes, contracts and node.toml beside protocol v1; wifi as the pilot (network@1 over Quickshell, radios@1 in Rust)](196-router-v2.md) | done |
| 197 | [The next leaves as nodes (audio, battery, brightness, bluetooth, one by one) and the bar's first `many` contract `indicator@1`; nodes ship their popouts](197-leaves-indicators.md) | done |
| 198 | [Rendering spaces: designs provide hosts, slots take contracts, one path for native and user components, `design@1`](198-spaces.md) | accepted (phases 1–3 done: view@1, design@1, the layout config, the bar on contracts; clock, weather, workspaces, tray, modes as nodes; the OSD, app entries, privacy@1. Open: lock cards, launcher, panels, overlays) |
| 199 | [Code standards for the node architecture: 300 lines hard, node skeletons, one live-test lib, design@1 enforced, gallery pins only, contracts crate data only, no committed schemas](199-dag-code-standards.md) | done |

Gaps not yet covered by any decision: [gaps.md](gaps.md)

## Template
```
# NNN Title
Status: · Source:

**Decision:** one line.
**Why:** one or two lines.
**Flaws:** what's weak about it.
**Open:** what's still undecided.
```
