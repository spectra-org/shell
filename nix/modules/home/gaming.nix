# programs.spectra.gaming: wraps whole packages so every game they start runs under spectra-mangohud.
{
    config,
    lib,
    pkgs,
    spectraSources,
    ...
}: let
    cfg = config.programs.spectra;
    g = cfg.gaming;
    smh = "${cfg.shell.package}/bin/spectra-mangohud";
    logDir = "${config.xdg.stateHome}/spectra/mangohud";
    wd = pkgs.callPackage (spectraSources.kit + "/nix/modules/lib/wrap-desktop.nix") {};

    wrap = flag: pkg:
        wd.wrap {
            inherit pkg;
            suffix = "spectra-mangohud";
            wrapper = ''makeWrapper ${smh} "$dst" --add-flags "${flag} $b"'';
            prefix = "${smh} ${flag}";
        };
in {
    options.programs.spectra.gaming = {
        mangohudConfig.enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = ''
                Write Spectra's MangoHud settings (draws nothing, logs for the game
                overlay into $XDG_STATE_HOME/spectra/mangohud) to
                ~/.config/spectra/MangoHud.conf, for MANGOHUD_CONFIGFILE in Steam's
                environment.
            '';
        };

        packages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [];
            example = lib.literalExpression "[ pkgs.vintagestory hytale-launcher ]";
            description = ''
                Packages whose programs and .desktop entries run under
                spectra-mangohud (Vulkan and OpenGL): native games and launchers whose
                game inherits the environment. Also installs the package.
            '';
        };

        vulkanPackages = lib.mkOption {
            type = lib.types.listOf lib.types.package;
            default = [];
            example = lib.literalExpression "[ pkgs.lutris ]";
            description = ''
                As `packages`, but only MangoHud's Vulkan layer (spectra-mangohud
                --vulkan, no LD_PRELOAD): for launchers like Lutris whose games are
                Proton/DXVK, so the launcher's own UI is not hooked.
            '';
        };
    };

    config = lib.mkIf cfg.shell.enable {
        xdg.configFile."spectra/MangoHud.conf" = lib.mkIf g.mangohudConfig.enable {
            text = builtins.readFile ../../../tools/mangohud/MangoHud.conf + "output_folder=${logDir}\n";
        };
        home.packages =
            g.packages
            ++ g.vulkanPackages
            ++ map (p: lib.hiPrio (wrap "" p)) g.packages
            ++ map (p: lib.hiPrio (wrap "--vulkan" p)) g.vulkanPackages;
    };
}
