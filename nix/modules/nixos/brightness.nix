# programs.spectra.brightness: i2c for external monitors (ddcutil).
{
    config,
    lib,
    ...
}: let
    top = config.programs.spectra;
in {
    imports = [((import ../../sources.nix).kit + "/nix/modules/nixos/common.nix")];

    options.programs.spectra.brightness.enable = lib.mkEnableOption ''
        i2c access for external monitors, so `spectra brightness` and the
        brightness keys can dim them too (DDC/CI through ddcutil). Turns on
        `hardware.i2c` and adds the users in `programs.spectra.users` to its
        group'';

    config = lib.mkIf top.brightness.enable {
        hardware.i2c.enable = true;
        # The group's members, not users.users.<name>.extraGroups: a list
        # derived from config.users.users would recurse into itself.
        users.groups.${config.hardware.i2c.group}.members = top.users;
    };
}
