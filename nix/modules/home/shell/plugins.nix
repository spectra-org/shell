# programs.spectra.plugins.<name>: a plugin's folder (or package), program and settings, written as [plugins.<name>].
{
    config,
    lib,
    pkgs,
    ...
}: let
    plugins = config.programs.spectra.plugins;
    src = p:
        if p.package != null
        then p.package
        else p.src;
    # The folder in the store, after `spectra plugin check` (plugin.toml, the program's
    # command, the look's files, the import lint unless unsafe_imports, and `settings`
    # against the ones it declares): a bad plugin or value fails the build, not the shell.
    checked = name: p:
        pkgs.runCommand "spectra-plugin-${name}" {} ''
            ${config.programs.spectra.shell.package}/bin/spectra plugin check ${lib.optionalString p.unsafe_imports "--unsafe-imports "}--settings ${lib.escapeShellArg (builtins.toJSON p.settings)} ${src p}
            cp -r ${src p} $out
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
                    description = "The plugin's own settings: `plugin.settings` in its look; its program gets them in `welcome` (running) and as JSON in `SPECTRA_SETTINGS`. Checked against the settings its `plugin.toml` declares (a refused value fails the build); the declared defaults fill in the rest.";
                };
                widget = lib.mkOption {
                    type = lib.types.nullOr (lib.types.attrsOf lib.types.anything);
                    default = null;
                    example = {position = "top-right";};
                    description = "Where its look's desktop widget goes (`position`, `monitor`, `follow`, `size`); null: no widget.";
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
                    description = "Its program's command (`sh -c`), over the folder's `[program] exec`; without a folder, a program in `running` mode.";
                };
                package = lib.mkOption {
                    type = lib.types.nullOr lib.types.package;
                    default = null;
                    description = "The plugin as a package whose output is its folder (with `plugin.toml`), e.g. the examples repo's `packages.<system>.disk-usage`; instead of `src`.";
                };
                args = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [];
                    description = "Words added to its program's command (each quoted for the shell).";
                };
                env = lib.mkOption {
                    type = lib.types.attrsOf lib.types.str;
                    default = {};
                    description = "Added to its program's environment.";
                };
                on_demand = lib.mkOption {
                    type = lib.types.bool;
                    default = false;
                    description = "Start a `running` program only while a `plugin:<name>` bar entry places it.";
                };
            };
        });
        default = {};
        example = lib.literalExpression ''
            {
              ws-windows = { src = ./plugins/ws-windows; settings.max = 5; };
              disk-usage = { package = plugins.packages.''${pkgs.system}.disk-usage; };
            }
        '';
        description = ''
            Plugins (a program, a look of QML files, or both), each written as
            `[plugins.<name>]` in config.toml and placed with a `plugin:<name>` bar entry.
            A small one defined in config.toml (a command in the bar, like Waybar's
            `custom`) is `programs.spectra.shell.settings.bar.custom`.
        '';
    };

    config = lib.mkIf (plugins != {}) {
        programs.spectra.shell.settings.plugins = lib.mapAttrs (name: p:
            {inherit (p) enable settings unsafe_imports args env on_demand;}
            // lib.optionalAttrs (src p != null) {src = "${checked name p}";}
            // lib.optionalAttrs (p.exec != null) {inherit (p) exec;}
            // lib.optionalAttrs (p.widget != null) {inherit (p) widget;})
        plugins;
    };
}
