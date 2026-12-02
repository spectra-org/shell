# What every area of the module check shares: the stubs, a consumer's pkgs, the evaluators.
{pkgs}: let
    inherit (pkgs) lib;
    stubs = import ../../stubs.nix {inherit lib;};
    optLib = import ((import ../../sources.nix).kit + "/nix/options/lib.nix") {inherit lib;};
in rec {
    inherit pkgs lib stubs;
    nc = builtins.unsafeDiscardStringContext;

    home = ../../modules/home;
    nixos = ../../modules/nixos;
    shell = ../../modules/home/shell;
    appHome = app: let
        s = import ../../sources.nix;
    in
        if app == "browser"
        then "${s.vault}/browser/nix/home"
        else "${s.${app}}/nix/home";
    appNixos = app: "${(import ../../sources.nix).${app}}/nix/nixos";

    # A consumer's pkgs whose quickshell differs from the flake's.
    marker = pkgs.writeShellScriptBin "qs" "";
    consumerPkgs = pkgs.extend (f: p: {quickshell = marker;});

    # Home Manager with `module` (a path) and more modules, on the consumer's pkgs.
    hmWith = module: extra:
        (lib.evalModules {
            modules = [stubs.hm module {_module.args.pkgs = consumerPkgs;}] ++ extra;
        }).config;
    hm = extra: hmWith home extra;
    # One module's own unit set: programs.spectra = set.
    alone = path: set: hmWith path [{programs.spectra = set;}];

    # The shell with `spectra` on top, unchecked.
    evalWith = spectra:
        hm [
            {
                programs.spectra =
                    lib.recursiveUpdate {
                        shell.enable = true;
                        advanced.checkConfig = false;
                    }
                    spectra;
            }
        ];

    nixosOf = module: extra:
        (lib.evalModules {
            modules = [stubs.nixos module {_module.args.pkgs = pkgs;}] ++ extra;
        }).config;
    nixosWith = set: nixosOf nixos [{programs.spectra = set;}];

    # Option values, not the generated files: reading those would import from a derivation.
    vals = c: lib.recursiveUpdate (optLib.clean c.settings) c.extraSettings;

    cfg = evalWith {shell.settings.monitors.comms = "DP-3";};

    # The typed example with every app, the Hyprland file and the checks.
    example = hm [
        ../../../docs/examples/home.nix
        {
            programs.spectra.advanced.checkConfig = false;
            programs.spectra.hyprland.enable = true;
        }
    ];
}
