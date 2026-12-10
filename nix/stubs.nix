# Stand-ins for the home-manager and NixOS options the modules set, so the
# checks and the docs evaluate them without either input.
{lib}: let
    t = lib.types;
    any = default:
        lib.mkOption {
            type = t.anything;
            inherit default;
        };
in {
    hm = {
        options = {
            home.packages = lib.mkOption {
                type = t.listOf t.anything;
                default = [];
            };
            home.sessionVariables = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            home.file = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            xdg.configFile = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            xdg.dataFile = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            home.homeDirectory = lib.mkOption {
                type = t.str;
                default = "/home/u";
            };
            xdg.stateHome = lib.mkOption {
                type = t.str;
                default = "/home/u/.local/state";
            };
            xdg.dataHome = lib.mkOption {
                type = t.str;
                default = "/home/u/.local/share";
            };
            xdg.configHome = lib.mkOption {
                type = t.str;
                default = "/home/u/.config";
            };
            xdg.systemDirs.data = lib.mkOption {
                type = t.listOf t.str;
                default = [];
            };
            systemd.user.services = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            systemd.user.targets = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            systemd.user.sessionVariables = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            warnings = lib.mkOption {
                type = t.listOf t.str;
                default = [];
            };
            assertions = any [];
            home.activation = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            # Home Manager's helpers as theming uses them.
            lib = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {
                    dag = {
                        entryAfter = after: data: {inherit after data;};
                        entryBefore = before: data: {inherit before data;};
                    };
                    file.mkOutOfStoreSymlink = p: "out-of-store:${p}";
                };
            };
            programs.btop.settings = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            programs.kitty.enable = any false;
            programs.kitty.extraConfig = lib.mkOption {
                type = t.lines;
                default = "";
            };
            programs.tmux.enable = any false;
            programs.tmux.extraConfig = lib.mkOption {
                type = t.lines;
                default = "";
            };
            programs.qutebrowser.enable = any false;
            programs.qutebrowser.extraConfig = lib.mkOption {
                type = t.lines;
                default = "";
            };
            programs.fish.enable = any false;
            programs.fish.interactiveShellInit = lib.mkOption {
                type = t.lines;
                default = "";
            };
            programs.starship.enable = any false;
            programs.starship.presets = any [];
            programs.starship.settings = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            stylix.targets.fish.enable = any true;
            stylix.targets.yazi.enable = any true;
            stylix.targets.bat.enable = any true;
            stylix.targets.fzf.enable = any true;
            stylix.icons = any {};
            dconf.settings = lib.mkOption {
                type = t.attrsOf (t.attrsOf t.anything);
                default = {};
            };
            qt.kvantum.enable = any false;
            qt.kvantum.settings = lib.mkOption {
                type = t.attrsOf (t.attrsOf t.anything);
                default = {};
            };
            programs.yazi.enable = any false;
            programs.yazi.theme = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            programs.bat.enable = any false;
            programs.bat.config = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            programs.delta.enable = any false;
            programs.delta.options = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            programs.fzf.enable = any false;
            programs.fzf.defaultOptions = lib.mkOption {
                type = t.listOf t.str;
                default = [];
            };
            programs.atuin.enable = any false;
            programs.atuin.settings = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            programs.lsd.enable = any false;
            programs.lsd.colors = lib.mkOption {
                type = t.either (t.attrsOf t.anything) t.path;
                default = {};
            };
            programs.neovim.enable = any false;
            programs.neovim.initLua = lib.mkOption {
                type = t.lines;
                default = "";
            };
        };
    };

    nixos = {
        options = {
            programs.gpu-screen-recorder.enable = any false;
            programs.steam.package = lib.mkOption {
                type = t.anything;
                default = null;
            };
            hardware.i2c.enable = any false;
            hardware.i2c.group = lib.mkOption {
                type = t.str;
                default = "i2c";
            };
            users.users = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            users.groups = lib.mkOption {
                type = t.attrsOf (t.submodule {
                    options.members = lib.mkOption {
                        type = t.listOf t.str;
                        default = [];
                    };
                });
                default = {};
            };
            boot.kernelModules = lib.mkOption {
                type = t.listOf t.str;
                default = [];
            };
            services.udev.extraRules = lib.mkOption {
                type = t.lines;
                default = "";
            };
            systemd.services = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
            services.gnome.at-spi2-core.enable = any false;
            services.upower.enable = any false;
            services.power-profiles-daemon.enable = any false;
            services.tlp.enable = any false;
            services.auto-cpufreq.enable = any false;
            services.logind.settings = lib.mkOption {
                type = t.attrsOf (t.attrsOf t.anything);
                default = {};
            };
            xdg.portal.extraPortals = lib.mkOption {
                type = t.listOf t.anything;
                default = [];
            };
            xdg.portal.config = lib.mkOption {
                type = t.attrsOf (t.attrsOf t.anything);
                default = {};
            };
            environment.sessionVariables = lib.mkOption {
                type = t.attrsOf t.anything;
                default = {};
            };
        };
    };
}
