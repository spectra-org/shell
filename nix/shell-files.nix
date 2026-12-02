# The installed shell tree (share/spectra/shell): the package copies it, the shell-load check loads it.
# Its links (links.txt) become files: the kit's from the kit package, the apps' QML from their repos.
{
    lib,
    runCommand,
    callPackage,
    spectra-qml-kit ? callPackage ((import ./sources.nix).kit + "/qml/nix/package.nix") {},
    sources ? lib.genAttrs ["music" "calendar" "home" "vault"] (n: (import ./sources.nix).${n}),
}: let
    tree = callPackage ./linked.nix {inherit spectra-qml-kit sources;} (lib.fileset.toSource {
        root = ../.;
        fileset = lib.fileset.unions [../shell ../links.txt];
    });
in
    runCommand "spectra-shell-files" {} ''
        cp -rL ${tree}/shell $out
        chmod -R u+w $out
        # Fonts: copied, not linked, so the shell dir is self-contained.
        mkdir -p $out/assets/fonts
        cp ${spectra-qml-kit}/assets/fonts/*.ttf $out/assets/fonts/
    ''
