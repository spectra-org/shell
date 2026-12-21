# programs.spectra.plugins.<name>: a QML or process plugin's folder and settings, written as [plugins.<name>].
{
    config,
    lib,
    ...
}: let
    plugins = config.programs.spectra.plugins;
in {
    options.programs.spectra.plugins = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
            options = {
                src = lib.mkOption {
                    type = lib.types.path;
                    description = "The plugin's folder (with `plugin.toml`), e.g. `./plugins/ws-windows`; copied to the Nix store.";
                };
                settings = lib.mkOption {
                    type = lib.types.attrsOf lib.types.anything;
                    default = {};
                    description = "The plugin's own settings, handed to it as `Spectra.config`.";
                };
                unsafe_imports = lib.mkOption {
                    type = lib.types.bool;
                    default = false;
                    description = "Let it import what the lint refuses (Quickshell.Hyprland, Mpris, Notifications, Io): a guardrail against accidents, not a sandbox.";
                };
            };
        });
        default = {};
        example = lib.literalExpression ''{ ws-windows = { src = ./plugins/ws-windows; settings.max = 5; }; }'';
        description = ''
            QML and process plugins, each written as `[plugins.<name>]` in config.toml. Command
            modules (a script in the bar, like Waybar's `custom`) are
            `programs.spectra.shell.settings.bar.custom`, placed with a `custom:<name>` entry.
        '';
    };

    config = lib.mkIf (plugins != {}) {
        programs.spectra.shell.settings.plugins =
            lib.mapAttrs (_: p: {
                src = "${p.src}";
                inherit (p) settings unsafe_imports;
            })
            plugins;
    };
}
