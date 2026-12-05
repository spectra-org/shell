# Eval-only check of the home-manager and NixOS modules (no home-manager input needed), one file per area.
# Each area asserts at evaluation and returns the shell lines that inspect what it built.
{pkgs}: let
    t = import ./lib.nix {inherit pkgs;};
    areas = map (f: import f t) [
        ./shell.nix
        ./apps.nix
        ./gaming.nix
        ./wrap-desktop.nix
        ./vault.nix
        ./theming.nix
        ./browser.nix
        ./hyprland.nix
        ./example.nix
        ./nixos.nix
        ./sources.nix
    ];
in
    pkgs.runCommand "hm-module-check" {} ''
        set -eu
        ${pkgs.lib.concatStrings areas}
        touch $out
    ''
