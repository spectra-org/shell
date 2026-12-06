# The pure QML/JS probes (tools/*-test) in qs off-screen: no session, no network,
# no daemon. The shell's links (the kit, the apps' QML) are files in the sandbox.
{inputs, ...}: {
    perSystem = {
        inputs',
        pkgs,
        lib,
        ...
    }: let
        plain = [
            "tray-match-test"
            "share-picker-test"
            "share-test"
            "window-symbols-test"
            "placement-test"
            "shortcut-test"
            "stream-test"
            "game-test"
            "drift-test"
        ];
        src =
            pkgs.callPackage ../linked.nix {
                spectra-qml-kit = inputs'.kit.packages.spectra-qml-kit;
                sources = {inherit (inputs) music calendar home vault;};
            } (lib.fileset.toSource {
                root = ../..;
                fileset = lib.fileset.unions ([../../tools/lib ../../tools/launcher-test ../../tools/edge-test ../../shell ../../links.txt] ++ map (n: ../../tools + "/${n}") plain);
            });
        qmlTest = name: args:
            pkgs.runCommand name {
                nativeBuildInputs = with pkgs; [bash coreutils gnugrep gnused quickshell];
                LANG = "C.UTF-8";
                FONTCONFIG_FILE = pkgs.makeFontsConf {fontDirectories = [];};
            } ''
                export HOME=$TMPDIR
                bash ${src}/tools/${name}/run.sh ${args}
                touch $out
            '';
    in {
        checks =
            lib.genAttrs plain (n: qmlTest n "")
            // {
                # keys and shell only: e2e needs the daemon, lag an X server.
                launcher-test = qmlTest "launcher-test" "${src}/shell keys shell";
                edge-test = qmlTest "edge-test" "${src}/shell";
            };
    };
}
