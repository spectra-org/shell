# A home-manager module using Spectra: the shape of a real setup (hosts
# replaced). Import the flake's module first:
#   inputs.spectra.url = "git+file:///path/to/spectra";   # or a git URL
#   home-manager.sharedModules = [ inputs.spectra.homeManagerModules.default ];
# Every option is in docs/options.md and on the docs site; the flake checks this file.
{config, ...}: let
    # sops-nix: config.sops.secrets.<name>.path; agenix: config.age.secrets.<name>.path.
    # Any path outside /nix/store works; never a Nix path literal (it would be
    # copied into the world-readable store).
    secret = name: "${config.xdg.configHome}/secrets/${name}";
in {
    programs.spectra = {
        shell = {
            enable = true;

            settings = {
                notifications.enable = true;
                notifications.history.place = "drawer";

                launcher.hidden = ["kvantummanager" "qt5ct" "qt6ct" "yazi"];

                bar = {
                    entries = ["workspaces" "spacer" "home" "tray:chat" "tray" "clock" "audio" "modes"];
                    audio = {
                        step = 0.05;
                        max = 1.5;
                    };
                    tray = {
                        rest_collapsed = true;
                        menu_icons = "glyphs";
                        groups = [
                            {
                                name = "chat";
                                items = ["vesktop" "signal-desktop" "zapzap" "teams-for-linux" "element-desktop"];
                            }
                        ];
                    };
                };

                wallpaper = {
                    default = "ulrich.art/mountain-sketches.jpg";
                    private = ["nsfw"];
                    modes.sharing = "bluegalaxy.jpg";
                };

                lock = {
                    at_start = true;
                    entries = ["clock" "date" "password" "weather" "battery" "media" "calendar" "notifications"];
                };

                monitors.media = "DP-2";
                compat.caelestia_shortcuts = true;

                weather.widget = {
                    follow = "covered";
                    monitor = "DP-2";
                    place = "dock";
                    position = "top-right";
                    look = "tiles";
                    hours = "curve";
                };

                media.widget = {
                    monitor = "DP-2";
                    place = "dock";
                    position = "bottom-right";
                    look = "app";
                    switcher = "bubbles";
                };

                sharing.indicator = {
                    frame = true;
                    frame_monitors = "shared";
                };
            };
        };

        # The calendar app: its own calendar.toml.
        calendar = {
            enable = true;
            settings = {
                # Accounts live in the app: add them on its Accounts page or
                # with `spectra-calendar login`. Optional: one declared here is
                # read-only in the app, and with password_file / password_command
                # it needs no sign-in on a fresh install:
                # accounts = [{
                #   name = "nextcloud";
                #   kind = "caldav";
                #   url = "https://cloud.example.org/remote.php/dav";
                #   username = "me";
                #   password_file = secret "nextcloud";
                # }];
                widget = {
                    enable = true;
                    monitor = "DP-2";
                    place = "dock";
                    dock = "panel";
                    position = "top-right";
                };
            };
        };

        music = {
            enable = true;
            settings = {
                lyrics.online = true;
                # Accounts live in the app: its Accounts page or
                # `spectra-music login`. Optional, read-only in the app when declared:
                # accounts = [
                #   {
                #     name = "navidrome";
                #     url = "https://music.example.org";
                #     username = "me";
                #     proxy_auth = "basic";
                #     proxy_same = true;
                #     password_file = secret "navidrome";
                #   }
                #   {
                #     name = "books";
                #     kind = "audiobookshelf";
                #     url = "https://abs.example.org";
                #     separate_libraries = [ "Hypno" ];
                #     api_key_file = secret "audiobookshelf";
                #   }
                # ];
            };
        };

        home = {
            enable = true;
            settings = {
                area = "bedroom";
                # The Home Assistant account lives in the app: the overview's
                # Accounts page or `spectra-home login`. Optional, read-only when
                # declared here:
                # url = "https://home.example.org";
                # token_file = secret "home-assistant";
                entities.show_unavailable = false;
                overview.place = "window";
            };
        };

        # The password vault with autofill (off by default: it turns the session's
        # accessibility on). Zen and Firefox (also a second Zen profile) need only
        # GNOME_ACCESSIBILITY=1, which this sets; Chromium browsers and Electron
        # apps get --force-renderer-accessibility through `packages`. A module
        # that calls .override on its package (nixcord's vesktop) takes an
        # overrideAttrs instead (see the option's description). NixOS:
        # programs.spectra.vault.autofill.enable = true (at-spi2-core).
        # vault = {
        #   enable = true;
        #   autofill = {
        #     enable = true;
        #     packages = [ pkgs.teams-for-linux pkgs.signal-desktop ];
        #   };
        #   passkeys.enable = true;   # NixOS: vault.passkeys.enable and programs.spectra.users
        #   browser.enable = true;    # the browser extension's host
        # };

        # Off by default: ~/.config/spectra/hyprland.lua with Spectra's binds and
        # layer rules (your hyprland.lua loads it); or merge the same binds into
        # home-manager's Hyprland config:
        #   wayland.windowManager.hyprland.settings = config.programs.spectra.hyprland.settings;
        # hyprland.enable = true;
    };
}
