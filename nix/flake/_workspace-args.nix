# The tests see the shell's links (the kit, the apps' QML) as links, as in a checkout.
{
    pkgs,
    inputs,
    inputs',
}: {
    testSrc =
        pkgs.callPackage ../linked.nix {
            spectra-qml-kit = inputs'.kit.packages.spectra-qml-kit;
            sources = inputs.nixpkgs.lib.genAttrs (import ../qml-apps.nix) (n: inputs.${n});
            asLinks = true;
        }
        ../..;
}
