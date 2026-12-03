# Everything for NixOS, each piece opt-in (nixosModules.default); the shell, the apps and their settings are home-manager's.
{
    imports = [
        ((import ../../sources.nix).kit + "/nix/modules/nixos/common.nix")
        ./recording.nix
        ./brightness.nix
        ./steam.nix
        ((import ../../sources.nix).vault + "/nix/nixos")
        ((import ../../sources.nix).theming + "/nix/nixos")
        ((import ../../sources.nix).files + "/nix/nixos")
    ];
}
