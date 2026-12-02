# The shell and its own parts, without any app (homeManagerModules.spectra-shell).
{
    imports = [
        ((import ../../../sources.nix).kit + "/nix/modules/home/common.nix")
        ./core.nix
        ./service.nix
        ../gaming.nix
        ../hyprland
        ../share-picker.nix
    ];
}
