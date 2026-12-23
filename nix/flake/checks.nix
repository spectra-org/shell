{
    inputs,
    self,
    ...
}: {
    # clippy, the tests, this repo's packages (the apps' are checked in their
    # repos), the module checks and the music switch VM.
    perSystem = {
        config,
        inputs',
        pkgs,
        system,
        ...
    }: {
        checks = {
            workspace-clippy = config.packages.spectra-workspace.clippy;
            workspace-tests = config.packages.spectra-workspace.tests;
            # The kit's tree checks on this repo (its cargo tests run most of them too; this adds the pins).
            lint = pkgs.runCommand "spectra-lint-check" {} ''
                ${inputs'.kit.packages.spectra-lint}/bin/spectra-lint ${../..}
                touch $out
            '';
            package-default = config.packages.default;
            package-spectra-workspace = config.packages.spectra-workspace;
            package-spectra-shell-files = config.packages.spectra-shell-files;
            package-docs = config.packages.docs;
            # AppLink starts an app from SPECTRA_<APP>_SHELL_DIR/<app>-app.qml (else from a path
            # the package does not have): the wrapper must name a dir that holds the entry.
            package-app-entries = pkgs.runCommand "package-app-entries" {} ''
                for app in music calendar; do
                  var=SPECTRA_$(echo $app | tr a-z A-Z)_SHELL_DIR
                  dir=$(grep "^export $var=" ${config.packages.default}/bin/spectra | sed "s/.*-'\(.*\)'}\$/\1/")
                  [ -n "$dir" ] || { echo "$app: the spectra wrapper sets no $var" >&2; exit 1; }
                  [ -f "$dir/$app-app.qml" ] || { echo "$app: $dir/$app-app.qml is missing" >&2; exit 1; }
                done
                touch $out
            '';
            hm-module = import ../tests/hm-module {inherit pkgs;};
            theming-stylix = import ../tests/theming-stylix.nix {inherit pkgs;};
            # A home-manager switch while music plays, in a NixOS VM (the full module's music unit).
            vm-music-switch = import ../vm/music-switch.nix {
                inherit pkgs;
                inherit (inputs'.music.packages) spectra-music;
            };
            # The installed shell tree loads in qs on a headless sway without a QML error.
            shell-load =
                pkgs.runCommand "shell-load" {
                    nativeBuildInputs = with pkgs; [bash coreutils gnugrep gnused dbus sway quickshell];
                    LANG = "C.UTF-8";
                    FONTCONFIG_FILE = pkgs.makeFontsConf {fontDirectories = [];};
                } ''
                    bash ${../../tools/shell-load/run.sh} ${config.packages.default.spectra-shell-files} 10
                    touch $out
                '';
            # The sample plugins pass `spectra plugin check` (what programs.spectra.plugins runs on each src),
            # the guide's smallest ones included (docs/plugins/README.md shows them).
            plugin-check = pkgs.runCommand "plugin-check" {nativeBuildInputs = [pkgs.python3];} ''
                for p in ws-windows window-count counter free-space; do
                  cp -r ${../../docs/examples/plugins}/$p $p && chmod -R u+w $p && patchShebangs $p >/dev/null
                  ${config.packages.default}/bin/spectra plugin check $p
                done
                touch $out
            '';
            # Runs of blank lines are squeezed: the renderer emits extra ones on some
            # machines (GitHub's runners), which Markdown ignores.
            docs-in-sync = pkgs.runCommand "docs-in-sync" {nativeBuildInputs = [pkgs.diffutils];} ''
                cat -s ${config.packages.docs}/options.md >built.md
                cat -s ${../../docs/options.md} >committed.md
                if ! cmp -s built.md committed.md; then
                  echo "docs/options.md is stale: run tools/nix-options/gen" >&2
                  diff -u committed.md built.md | head -80 >&2 || true
                  exit 1
                fi
                touch $out
            '';
            # `users` derived from config.users.users must not recurse (brightness and passkeys).
            nixos-brightness-users = let
                sys = inputs.nixpkgs.lib.nixosSystem {
                    inherit system;
                    modules = [
                        self.nixosModules.default
                        ({
                            config,
                            lib,
                            ...
                        }: {
                            users.users.me = {
                                isNormalUser = true;
                                group = "users";
                            };
                            users.users.other = {
                                isNormalUser = true;
                                group = "users";
                            };
                            programs.spectra = {
                                users = lib.attrNames (lib.filterAttrs (_: u: u.isNormalUser) config.users.users);
                                brightness.enable = true;
                                vault.passkeys.enable = true;
                            };
                        })
                    ];
                };
                members = sys.config.users.groups.i2c.members;
                fido = sys.config.users.groups.spectra-fido.members;
            in
                assert pkgs.lib.assertMsg (members == ["me" "other"]) "i2c members: ${toString members}";
                assert pkgs.lib.assertMsg (fido == ["me" "other"]) "spectra-fido members: ${toString fido}";
                    pkgs.runCommand "nixos-brightness-users" {} "touch $out";
            # The laptop preset against real nixpkgs: its options exist and nixpkgs' own
            # assertions (ppd vs TLP) hold, with and without TLP.
            nixos-laptop = let
                laptop = extra:
                    (inputs.nixpkgs.lib.nixosSystem {
                        inherit system;
                        modules = [
                            self.nixosModules.default
                            {
                                programs.spectra = {
                                    users = ["me"];
                                    laptop.enable = true;
                                };
                                fileSystems."/" = {
                                    device = "none";
                                    fsType = "tmpfs";
                                };
                                boot.loader.grub.enable = false;
                                system.stateVersion = "25.11";
                            }
                            extra
                        ];
                    }).config;
                failed = c: map (a: a.message) (pkgs.lib.filter (a: !a.assertion) c.assertions);
                plain = laptop {};
                tlp = laptop {services.tlp.enable = true;};
            in
                assert pkgs.lib.assertMsg (plain.services.upower.enable && plain.services.power-profiles-daemon.enable) "laptop: upower and ppd";
                assert pkgs.lib.assertMsg (plain.users.groups.video.members == ["me"] && pkgs.lib.hasInfix ''SUBSYSTEM=="backlight"'' plain.services.udev.extraRules) "laptop: backlight rule and video group";
                assert pkgs.lib.assertMsg (plain.services.logind.settings.Login.HandleLidSwitchDocked == "ignore" && plain.services.logind.settings.Login.HandleLidSwitch == "suspend") "laptop: logind's lid settings";
                assert pkgs.lib.assertMsg (!tlp.services.power-profiles-daemon.enable && tlp.services.upower.enable) "laptop: no ppd beside TLP";
                assert pkgs.lib.assertMsg (failed plain == [] && failed tlp == []) "laptop assertions: ${toString (failed plain ++ failed tlp)}";
                    pkgs.runCommand "nixos-laptop" {} "touch $out";
            # The example's files pass `spectra config check` (builds spectra).
            example-config = let
                ex =
                    (pkgs.lib.evalModules {
                        modules = [
                            (import ../stubs.nix {inherit (pkgs) lib;}).hm
                            ../modules/home
                            ../../docs/examples/home.nix
                            ../../docs/examples/meeting.nix
                            {_module.args.pkgs = pkgs;}
                        ];
                    }).config;
            in
                pkgs.linkFarm "example-config" (pkgs.lib.mapAttrsToList (n: f: {
                        name = n;
                        path = f.source;
                    })
                    (pkgs.lib.filterAttrs (n: _: pkgs.lib.hasSuffix ".toml" n) ex.xdg.configFile));
        };
    };
}
