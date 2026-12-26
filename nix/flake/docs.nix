# What the docs site (spectra-org.github.io, 147) builds from: lib.docs (this
# repo's units' docs/ fragments, the gallery, the scheme files, the version)
# and the schemas and the example config as packages.
{
    inputs,
    self,
    lib,
    ...
}: let
    fragmentsIn = root:
        lib.mapAttrs' (n: _: lib.nameValuePair n (root + "/${n}/docs"))
        (lib.filterAttrs (n: t: t == "directory" && builtins.pathExists (root + "/${n}/docs/intro.md")) (builtins.readDir root));
    # Every `programs.spectra.*` option of the NixOS and home-manager modules
    # but the generated `settings` (the schemas document those). The apps'
    # modules come from the inputs, so --override-input reaches them.
    nixOptions = pkgs: let
        nixos =
            (inputs.nixpkgs.lib.nixosSystem {
                inherit (pkgs.stdenv.hostPlatform) system;
                modules = [
                    ../modules/nixos/recording.nix
                    ../modules/nixos/brightness.nix
                    ../modules/nixos/laptop.nix
                    ../modules/nixos/steam.nix
                    "${inputs.vault}/nix/nixos"
                    "${inputs.theming}/nix/nixos"
                    "${inputs.files}/nix/nixos"
                ];
            }).options;
        home =
            (lib.evalModules {
                modules =
                    [
                        (import ../stubs.nix {inherit lib;}).hm
                        ../modules/home/shell
                        "${inputs.vault}/browser/nix/home"
                        {_module.args.pkgs = pkgs;}
                    ]
                    ++ map (a: "${inputs.${a}}/nix/home") ["music" "calendar" "home" "vault" "theming" "files" "connect" "nextcloud"];
            }).options;
        text = v:
            if v == null
            then null
            else if builtins.isAttrs v && v ? text
            then v.text
            else builtins.toJSON v;
        list = module: opts:
            map (o: {
                inherit module;
                inherit (o) name description type;
                default = text (o.default or null);
                example = text (o.example or null);
            }) (lib.filter (o: o.visible && !o.internal && !(lib.hasInfix ".settings" o.name))
                (lib.optionAttrSetToDocList opts.programs.spectra));
    in
        list "nixos" nixos ++ list "home-manager" home;
in {
    flake.lib.docs = {
        fragments = fragmentsIn ../../crates;
        # The plugin guide: the Plugins page shows the first sections of
        # plugins/README.md, with the small plugins it links (examples/plugins).
        plugins = {
            root = ../../docs;
            page = "plugins/README.md";
        };
        colours = ../../crates/core/schemes;
        version = (lib.importTOML ../../crates/spectra/Cargo.toml).package.version;
        # The gallery renders the shell with the kit's and the apps' QML linked in.
        gallery = pkgs: let
            kit = inputs.kit.packages.${pkgs.stdenv.hostPlatform.system};
        in
            import ../../tools/gallery/renders.nix {
                inherit pkgs lib;
                inherit (kit) fonts;
                pluginExamples = examples:
                    pkgs.callPackage ../../tools/gallery/plugin-examples.nix {
                        spectra = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
                        inherit examples;
                    };
                src =
                    pkgs.callPackage ../linked.nix {
                        spectra-qml-kit = kit.spectra-qml-kit;
                        sources = inputs.nixpkgs.lib.genAttrs (import ../qml-apps.nix) (n: inputs.${n});
                    } (lib.fileset.toSource {
                        root = ../..;
                        fileset = lib.fileset.unions [../../tools/gallery ../../tools/lib ../../shell ../../nodes ../../links.txt];
                    });
            };
    };
    perSystem = {
        config,
        pkgs,
        system,
        ...
    }: {
        packages = {
            config-schemas = pkgs.runCommand "config-schemas" {} ''
                mkdir -p $out
                for f in spectra music calendar home vault theming files connect nextcloud; do
                  HOME=/ ${config.packages.default}/bin/spectra config schema $f > $out/$f.json
                done
                HOME=/ ${config.packages.default}/bin/spectra --help > $out/cli.txt
                # The shipped modes and what they hold (the presets, the features'
                # additions at their defaults) and every condition and setting a
                # mode can use: the docs site's mode switch.
                HOME=/ ${config.packages.default}/bin/spectra rules list --json > $out/reactions.json
                HOME=/ ${config.packages.default}/bin/spectra rules list --kinds --json > $out/reaction-kinds.json
                # The plugin reference: the process protocol's messages (JSON
                # Schema) and the QML api from its QML files' comments.
                HOME=/ ${config.packages.default}/bin/spectra plugin schema > $out/plugin-protocol.json
                ${pkgs.python3}/bin/python3 ${../../tools/plugin-api/gen.py} ${../../shell/modules/plugins} > $out/plugin-qml-api.json
            '';
            docs-example = pkgs.runCommand "docs-example" {} ''
                cp -rL ${self.checks.${system}.example-config} $out
                chmod u+w $out
                cp ${../../docs/examples/home.nix} $out/home.nix
            '';
            nix-options = pkgs.writeText "nix-options.json" (builtins.toJSON (nixOptions pkgs));
        };
    };
}
