# Everything for NixOS from `sources` (repo -> its tree; see ../home/all.nix).
sources: {
    _file = ./all.nix;
    imports = [
        (sources.kit + "/nix/modules/nixos/common.nix")
        ./recording.nix
        ./brightness.nix
        ./laptop.nix
        ./steam.nix
        (sources.vault + "/nix/nixos")
        (sources.theming + "/nix/nixos")
        (sources.files + "/nix/nixos")
    ];
}
