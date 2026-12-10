# Everything for home-manager from `sources` (repo -> its tree): the flake
# passes its inputs (so --override-input reaches the modules), default.nix
# flake.lock's revisions (../../sources.nix).
sources: {
    _file = ./all.nix;
    imports = [
        (import ./shell/all.nix sources)
        (sources.music + "/nix/home")
        (sources.calendar + "/nix/home")
        (sources.home + "/nix/home")
        (sources.vault + "/nix/home")
        (sources.theming + "/nix/home")
        (sources.files + "/nix/home")
        (sources.connect + "/nix/home")
        (sources.nextcloud + "/nix/home")
        (sources.vault + "/browser/nix/home")
    ];
}
