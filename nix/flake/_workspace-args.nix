# The tests see the shell's links (the kit, the apps' QML) as links, as in a checkout.
{
    pkgs,
    inputs,
    inputs',
}: {
    testSrc =
        pkgs.callPackage ../linked.nix {
            spectra-qml-kit = inputs'.kit.packages.spectra-qml-kit;
            sources = {inherit (inputs) music calendar home vault connect nextcloud;};
            asLinks = true;
        }
        ../..;
}
