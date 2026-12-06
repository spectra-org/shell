# A stand-in tree for the sources test (160): the real module, plus a marker
# that shows the modules were built from this tree.
{lib, ...}: {
    imports = [((import ../../../../../../../sources.nix).kit + "/nix/modules/home/common.nix")];
    options.spectraTest.kitHome = lib.mkOption {default = true;};
}
