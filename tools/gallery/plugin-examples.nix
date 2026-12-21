# The example plugins' state for the gallery (plugin-examples.sh in the build
# sandbox): every example placed by its own example.toml (@src@: its folder,
# shebangs patched for the sandbox), the daemon's state.plugins in state.json.
#   examples: [{ name, src, config }] (the plugins repo's lib.examples)
{
    pkgs,
    lib,
    spectra,
    examples,
}: let
    # The folders with their scripts' interpreters in the store.
    folder = e:
        pkgs.runCommand "plugin-${e.name}" {buildInputs = [pkgs.python3 pkgs.bash];} ''
            cp -r ${e.src} $out
            chmod -R u+w $out
            patchShebangs $out
        '';
    # @src@ stays a marker per example until the build (fromTOML takes no store paths).
    mark = e: "@src-${e.name}@";
    read = e: builtins.fromTOML (lib.replaceStrings ["@src@"] [(mark e)] (builtins.readFile "${e.src}/${e.config}"));
    parts = map read examples;
    config =
        lib.foldl' lib.recursiveUpdate {} (map (p: removeAttrs p ["bar"]) parts)
        // {
            bar = {
                entries = ["workspaces" "spacer"] ++ lib.concatMap (p: p.bar.entries or []) parts ++ ["clock" "audio" "modes"];
                custom = lib.concatMap (p: p.bar.custom or []) parts;
            };
            # As tools/sandbox: nothing that reaches the desktop or the network.
            notifications.enable = false;
            weather.enable = false;
            screenshot.enable = false;
            record.enable = false;
            brightness.enable = false;
            lock.fingerprint = "off";
            fingerprint.enable = false;
        };
    configFile = (pkgs.formats.toml {}).generate "plugin-examples.toml" config;
in
    pkgs.runCommand "gallery-plugin-examples" {
        nativeBuildInputs = with pkgs; [bash coreutils dbus git jq socat];
    } ''
        sed ${lib.concatMapStringsSep " " (e: "-e 's|${mark e}|${folder e}|g'") examples} ${configFile} >config.toml
        bash ${./plugin-examples.sh} $out ${spectra}/bin/spectra config.toml
    ''
