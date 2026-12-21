# programs.spectra.plugins.<name>: a QML or process plugin's folder, program and settings, written as [plugins.<name>].
{
    config,
    lib,
    ...
}: let
    plugins = config.programs.spectra.plugins;
    exec = p:
        if p.exec != null
        then p.exec
        else if p.package != null
        then lib.getExe p.package
        else null;
in {
    options.programs.spectra.plugins = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
            options = {
                src = lib.mkOption {
                    type = lib.types.nullOr lib.types.path;
                    default = null;
                    description = "The plugin's folder (with `plugin.toml`), e.g. `./plugins/ws-windows`; copied to the Nix store. Default: `~/.config/spectra/plugins/<name>`.";
                };
                settings = lib.mkOption {
                    type = lib.types.attrsOf lib.types.anything;
                    default = {};
                    description = "The plugin's own settings, handed to it as `Spectra.config` (QML) or in `welcome` (process).";
                };
                unsafe_imports = lib.mkOption {
                    type = lib.types.bool;
                    default = false;
                    description = "Let it import what the lint refuses (Quickshell.Hyprland, Mpris, Notifications, Io): a guardrail against accidents, not a sandbox.";
                };
                exec = lib.mkOption {
                    type = lib.types.nullOr lib.types.str;
                    default = null;
                    example = lib.literalExpression ''"''${pkgs.my-plugin}/bin/my-plugin"'';
                    description = "A process plugin's program (docs/plugin-protocol.md), run without a shell; wins over `package` and the folder's `plugin.toml`.";
                };
                package = lib.mkOption {
                    type = lib.types.nullOr lib.types.package;
                    default = null;
                    description = "A process plugin as a package: its main program (`meta.mainProgram`) becomes `exec`.";
                };
                args = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [];
                    description = "The process plugin's arguments.";
                };
                env = lib.mkOption {
                    type = lib.types.attrsOf lib.types.str;
                    default = {};
                    description = "Added to the process plugin's environment.";
                };
                on_demand = lib.mkOption {
                    type = lib.types.bool;
                    default = false;
                    description = "Start the process plugin only while a `plugin:<name>` bar entry places it.";
                };
            };
        });
        default = {};
        example = lib.literalExpression ''
            {
              ws-windows = { src = ./plugins/ws-windows; settings.max = 5; };
              vpn = { package = pkgs.my-vpn-plugin; on_demand = true; };
            }
        '';
        description = ''
            QML and process plugins, each written as `[plugins.<name>]` in config.toml and
            placed with a `plugin:<name>` bar entry. Command modules (a script in the bar,
            like Waybar's `custom`) are `programs.spectra.shell.settings.bar.custom`, placed
            with a `custom:<name>` entry.
        '';
    };

    config = lib.mkIf (plugins != {}) {
        programs.spectra.shell.settings.plugins = lib.mapAttrs (_: p:
            {inherit (p) settings unsafe_imports args env on_demand;}
            // lib.optionalAttrs (p.src != null) {src = "${p.src}";}
            // lib.optionalAttrs (exec p != null) {exec = exec p;})
        plugins;
    };
}
