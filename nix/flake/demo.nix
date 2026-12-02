# The demo video recorder (149, 151): `nix run .#demo-video -- [--out DIR]`; the
# monorepo's nix/flake/demo.nix with vw_register from the vault repo.
{
    perSystem = {
        inputs',
        config,
        pkgs,
        lib,
        ...
    }: let
        p = config.packages;
        # The binaries the recorder puts first on PATH (the apps' wrappers find their QML).
        bin = pkgs.symlinkJoin {
            name = "spectra-demo-bin";
            paths = [p.default p.spectra-music p.spectra-calendar p.spectra-vault p.spectra-theming];
        };
        # The script's folder layout (tools/demo beside tools/lib, the gallery's covers and avatars).
        tree = pkgs.runCommand "spectra-demo-tools" {} ''
            mkdir -p $out/tools/gallery/icons
            cp -r ${../../tools/demo} $out/tools/demo
            cp -r ${../../tools/lib} $out/tools/lib
            cp -r ${../../tools/gallery/icons/covers} $out/tools/gallery/icons/covers
            cp -r ${../../tools/gallery/icons/pictures} $out/tools/gallery/icons/pictures
        '';
        clock = pkgs.runCommandCC "spectra-demo-clock.so" {} ''
            cc -shared -fPIC -O2 -Wall -o $out ${../../tools/demo/clock.c}
        '';
        vm = args:
            import ../vm/demo-video.nix ({
                    inherit pkgs;
                    inherit (p) demo-video;
                }
                // args);
        gi = with pkgs; [gtk3 pango.out gdk-pixbuf harfbuzz at-spi2-core atk glib.out gobject-introspection];
    in {
        packages.demo-video = pkgs.writeShellApplication {
            name = "demo-video";
            runtimeInputs = with pkgs; [
                labwc
                wlr-randr
                wlrctl
                wf-recorder
                wtype
                ffmpeg-headless
                imagemagick
                quickshell
                kitty
                navidrome
                radicale
                vaultwarden
                curl
                at-spi2-core
                pipewire
                wireplumber
                dbus
                util-linux
                iproute2
                coreutils
                gnugrep
                procps
                (python3.withPackages (ps: [ps.dbus-python ps.pygobject3 ps.pywayland]))
                hyprland
            ];
            text = ''
                export DEMO_FONT_DIR=${p.fonts} DEMO_CLOCK_LIB=${clock} DEMO_REPO=${tree} DEMO_BIN=${bin}/bin DEMO_SHELL_DIR=${p.default}/share/spectra/shell
                export SPECTRA_VAULT=${p.spectra-vault}/bin/spectra-vault DEMO_VW_REGISTER=${inputs'.vault.packages.spectra-workspace.examples}/bin/vw_register
                # The pinned Hyprland (0.57 or newer nests in labwc); DEMO_HYPRLAND overrides it.
                export DEMO_HYPRLAND=''${DEMO_HYPRLAND:-${pkgs.hyprland}/bin/Hyprland}
                export DEMO_ATSPI=${pkgs.at-spi2-core} DEMO_VPTR_XML=${pkgs.wlr-protocols}/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml
                export DEMO_DATA_DIRS=${lib.makeSearchPath "share" (with pkgs; [papirus-icon-theme hicolor-icon-theme adwaita-icon-theme gsettings-desktop-schemas gtk3])}
                export GI_TYPELIB_PATH=${lib.makeSearchPath "lib/girepository-1.0" gi}
                exec ${tree}/tools/demo/record "$@"
            '';
        };
        # The same recorder in a NixOS VM without a GPU (needs KVM), as the
        # release workflow runs it (151). Not flake checks: too slow for every push.
        # The story at real speed with its checks (~3.5 min).
        packages.demo-check = vm {name = "check";};
        packages.demo-smoke = vm {
            name = "smoke";
            scenario = "smoke";
        };
        # The story 25 times slower: every frame drawn (~40 min on 4 cores).
        packages.demo-capture = vm {
            name = "capture";
            slow = 25;
            keep = true;
        };
        # demo.webm, demo.mp4, poster.png and the key frames.
        packages.demo-recording = pkgs.runCommand "spectra-demo-video" {nativeBuildInputs = [pkgs.ffmpeg-headless];} ''
            mkdir $out
            bash ${tree}/tools/demo/encode ${p.demo-capture}/out/raw.mkv $out
            cp -r ${p.demo-capture}/out/frames $out/frames
        '';
    };
}
