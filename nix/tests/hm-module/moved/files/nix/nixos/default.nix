# A stand-in tree for the sources test (160): the real module, plus a marker
# that shows the modules were built from this tree.
{lib, ...}: {
    imports = [((import ../../../../../../sources.nix).files + "/nix/nixos")];
    options.spectraTest.filesNixos = lib.mkOption {default = true;};
}
