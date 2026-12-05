# programs.spectra.shell.{enable,package,design,settings}: the shell's package and config.toml.
# Uses the consumer's pkgs, never the flake's nixpkgs: a mismatched Quickshell has no EGL.
{
    config,
    lib,
    pkgs,
    spectraSources,
    ...
}: let
    cfg = config.programs.spectra;
    sh = cfg.shell;
    src = spectraSources;
    s = import (src.kit + "/nix/modules/lib/settings.nix") {inherit config lib pkgs;};
    values = s.values sh;
    file = s.render "spectra" values;
    # The apps the shell bundles, when their modules are imported (the shell alone has none).
    app = name:
        if cfg.${name}.enable or false
        then cfg.${name}.package
        else null;
    # The kit's and the apps' parts from the same trees as the modules.
    qmlKit = pkgs.callPackage (src.kit + "/qml/nix/package.nix") {};
in {
    options.programs.spectra.shell = {
        enable = lib.mkEnableOption "the Spectra desktop shell (daemon + Quickshell shell)";

        package = lib.mkOption {
            type = lib.types.package;
            default = pkgs.callPackage ../../../package.nix {
                spectra-music = cfg.music.package or (pkgs.callPackage (src.music + "/nix/package.nix") {quickshell = cfg.advanced.quickshell;});
                spectra-calendar = app "calendar";
                spectra-home = app "home";
                spectra-vault = app "vault";
                spectra-qml-kit = qmlKit;
                spectra-workspace = pkgs.callPackage ../../../workspace.nix {
                    craneLib = pkgs.callPackage ../../../crane.nix {craneSrc = src.crane;};
                    spectraDeps = lib.genAttrs (import ../../../deps.nix) (n: src.${n});
                };
                spectra-shell-files = pkgs.callPackage ../../../shell-files.nix {
                    spectra-qml-kit = qmlKit;
                    sources = lib.genAttrs ["music" "calendar" "home" "vault"] (n: src.${n});
                };
            };
            defaultText = lib.literalExpression "pkgs.callPackage ./package.nix { spectra-music = config.programs.spectra.music.package; spectra-calendar = (when calendar.enable) config.programs.spectra.calendar.package; spectra-home = (when home.enable) config.programs.spectra.home.package; spectra-vault = (when vault.enable) config.programs.spectra.vault.package; }";
            description = "The spectra package (daemon, CLI and shell files).";
        };

        design = lib.mkOption {
            type = lib.types.enum ["minimal"];
            default = "minimal";
            description = ''
                Which design the shell loads (SPECTRA_DESIGN). Extend the enum list in
                this file whenever a design is added under shell/designs/.
            '';
        };

        settings = s.settingsOption ../../../options/generated/spectra.nix "config.toml" ''{ bar.entries = [ "workspaces" "clock" ]; weather.location = "Vienna"; }'';
        extraSettings = s.extraOption "config.toml";

        configFile = lib.mkOption {
            type = lib.types.nullOr lib.types.path;
            readOnly = true;
            internal = true;
            default = file;
            description = "The generated config.toml (null: none written).";
        };
    };

    config = lib.mkMerge [
        {warnings = s.storeWarnings "shell.settings" values;}
        (lib.mkIf sh.enable {
            home.packages = [sh.package];
            xdg.configFile."spectra/config.toml" = lib.mkIf (file != null) {source = file;};
        })
    ];
}
