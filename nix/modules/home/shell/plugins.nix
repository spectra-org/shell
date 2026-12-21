# programs.spectra.plugins.<name>: a QML or process plugin's folder, program and settings, written as [plugins.<name>].
{
    config,
    lib,
    pkgs,
    ...
}: let
    plugins = config.programs.spectra.plugins;
    exec = p:
        if p.exec != null
        then p.exec
        else if p.package != null
        then lib.getExe p.package
        else null;
    # The folder in the store, after `spectra plugin check` (plugin.toml, slot files,
    # the import lint unless unsafe_imports; a process plugin's `[process] exec`
    # unless exec or package names the program): a bad plugin fails the build, not the shell.
    checked = name: p:
        if exec p != null
        then p.src
        else
            pkgs.runCommand "spectra-plugin-${name}" {} ''
                ${config.programs.spectra.shell.package}/bin/spectra plugin check ${lib.optionalString p.unsafe_imports "--unsafe-imports "}${p.src}
                cp -r ${p.src} $out
            '';
in {
    options.programs.spectra.plugins = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
            options = {
                enable = lib.mkOption {
                    type = lib.types.bool;
                    default = true;
                    description = "Load it.";
                };
                src = lib.mkOption {
                    type = lib.types.nullOr lib.types.path;
                    default = null;
                    description = "The plugin's folder (with `plugin.toml`), e.g. `./plugins/ws-windows`; checked (`spectra plugin check`) and copied to the Nix store. Default: `~/.config/spectra/plugins/<name>`.";
                };
                settings = lib.mkOption {
                    type = lib.types.attrsOf lib.types.anything;
                    default = {};
                    description = "The plugin's own settings, handed to it as `plugin.settings` (QML) or in `welcome` (process).";
                };
                widget = lib.mkOption {
                    type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
                    default = null;
                    example = {position = "top-right";};
                    description = "A QML plugin's desktop widget place (`position`, `monitor`, `follow`, `size`); null: no widget.";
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
                    description = "A process plugin's program (docs/plugins/protocol.md), run without a shell; wins over `package` and the folder's `plugin.toml`.";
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
        programs.spectra.shell.settings.plugins = lib.mapAttrs (name: p:
            {inherit (p) enable settings unsafe_imports args env on_demand;}
            // lib.optionalAttrs (p.src != null) {src = "${checked name p}";}
            // lib.optionalAttrs (exec p != null) {exec = exec p;}
            // lib.optionalAttrs (p.widget != null) {inherit (p) widget;})
        plugins;
    };
}
