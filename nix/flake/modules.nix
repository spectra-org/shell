{
    inputs,
    lib,
    ...
}: let
    # By path, so a part imported next to `default` is the same module, not a second copy.
    module = path: {imports = [path];};
    # The trees the modules build from: the flake's inputs, so --override-input
    # reaches them (160); nix/sources.nix only serves a path import.
    sources = lib.mapAttrs (_: i: i.outPath) inputs;
in {
    flake = {
        # default: the shell and every app (the apps' modules from their repos). The
        # parts: the shell without apps, each app alone (125 U1), under the names the
        # monorepo had.
        homeManagerModules = {
            default = import ../modules/home/all.nix sources;
            spectra-shell = import ../modules/home/shell/all.nix sources;
            spectra-music = module "${inputs.music}/nix/home";
            spectra-calendar = module "${inputs.calendar}/nix/home";
            spectra-home = module "${inputs.home}/nix/home";
            spectra-vault = module "${inputs.vault}/nix/home";
            spectra-browser = module "${inputs.vault}/browser/nix/home";
            spectra-theming = module "${inputs.theming}/nix/home";
            spectra-files = module "${inputs.files}/nix/home";
            spectra-connect = module "${inputs.connect}/nix/home";
            spectra-nextcloud = module "${inputs.nextcloud}/nix/home";
        };
        nixosModules = {
            default = import ../modules/nixos/all.nix sources;
            spectra-vault = module "${inputs.vault}/nix/nixos";
            spectra-theming = module "${inputs.theming}/nix/nixos";
            spectra-files = module "${inputs.files}/nix/nixos";
            inherit (inputs.vault.nixosModules) spectra-vault-fido;
        };
    };
}
