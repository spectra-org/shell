# A stand-in tree for the sources test (160): the real module, plus a marker
# that shows the modules were built from this tree.
{lib, ...}: {
    imports = [((import ../../../../../../../sources.nix).kit + "/nix/modules/nixos/common.nix")];
    options.spectraTest.kitNixos = lib.mkOption {default = true;};
}
