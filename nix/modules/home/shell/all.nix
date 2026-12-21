# The shell from `sources` (repo -> its tree; see ../all.nix). The key makes it
# one module however often it is imported; spectraSources hands the trees to
# the parts that build packages.
sources: {
    _file = ./all.nix;
    key = "spectra-shell";
    imports = [
        (sources.kit + "/nix/modules/home/common.nix")
        ./core.nix
        ./service.nix
        ./polkit.nix
        ./plugins.nix
        ../gaming.nix
        ../hyprland
        ../share-picker.nix
    ];
    _module.args.spectraSources = sources;
}
