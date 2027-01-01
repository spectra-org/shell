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
            "status-group-test"
            "radios-test"
            "wifi-ui-test"
            "share-picker-test"
            "share-test"
            "window-symbols-test"
            "placement-test"
            "shortcut-test"
            "stream-test"
            "game-test"
            "drift-test"
            "connect-menu-test"
            "wallclock-test"
            "view-override-test"
        ];
        src =
            pkgs.callPackage ../linked.nix {
                spectra-qml-kit = inputs'.kit.packages.spectra-qml-kit;
                sources = inputs.nixpkgs.lib.genAttrs (import ../qml-apps.nix) (n: inputs.${n});
            } (lib.fileset.toSource {
                root = ../..;
                fileset = lib.fileset.unions ([../../tools/lib ../../tools/launcher-test ../../tools/edge-test ../../tools/welcome-ui-test ../../tools/lock-fingerprint-test ../../shell ../../nodes ../../links.txt] ++ map (n: ../../tools + "/${n}") plain);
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
                launcher-test = qmlTest "launcher-test" "${src}/shell keys reopen shell";
                edge-test = qmlTest "edge-test" "${src}/shell";
                welcome-ui-test = qmlTest "welcome-ui-test" "${src}/shell";
                # Stand-in PAM modules only (never pam_fprintd); pgrep checks the abort.
                lock-fingerprint-test = (qmlTest "lock-fingerprint-test" "").overrideAttrs (o: {
                    nativeBuildInputs = o.nativeBuildInputs ++ [pkgs.procps];
                    PAM_LIB = "${pkgs.pam}/lib/security";
                });
            };
    };
}
