# The gallery rendered in the build sandbox (Xvfb, Mesa llvmpipe), every labelled
# cell as its own PNG too: the docs site's pictures (147). One folder per
# scheme: <scheme>/<Page>-<style>.png and <Page>-<style>--<cell>.png.
#   render { jobs = [ { style = "filled"; scale = 1; pages = [ "Lock" … ]; } … ]; schemes = [ … ]; }
#   (scale: the device pixel ratio, GALLERY_SCALE; plugins: the plugins repo's
#   lib.examples, for the pages that show them: GALLERY_PLUGINS)
{
    pkgs,
    lib,
    src, # the repo's tools/gallery, tools/lib, shell and what it links
    fonts,
    pluginExamples, # examples -> their state (plugin-examples.nix)
}: let
    schemeDir = ../../crates/core/schemes;
    # theme.json for GALLERY_THEME: the scheme file's roles and its mode.
    themeFile = name: let
        s = lib.importJSON (schemeDir + "/${name}.json");
    in
        pkgs.writeText "${name}-theme.json" (builtins.toJSON {
            version = 1;
            scheme = name;
            mode = s.mode or "dark";
            colours = removeAttrs s ["mode"];
        });
    # Seconds for one job's qs run: a shared CI runner (llvmpipe, a build beside it)
    # took ~13 s a page with its cells; a page at scale 2 costs ~4 times that.
    timeoutFor = job: let
        s = job.scale or 1;
    in
        120 + 60 * s * s * lib.length job.pages;
in
    {
        jobs,
        schemes ? ["catppuccin-macchiato" "catppuccin-latte"],
        plugins ? null,
    }:
        pkgs.runCommand "gallery-renders" ({
                nativeBuildInputs = with pkgs; [bash coreutils gnugrep gnused iproute2 quickshell xvfb];
                LANG = "C.UTF-8";
                # world-clock asks `date` for its zones' offsets; UTC is the
                # pictures' local zone (London in winter shows the bar's time).
                TZ = "UTC";
                TZDIR = "${pkgs.tzdata}/share/zoneinfo";
                FONTCONFIG_FILE = pkgs.makeFontsConf {fontDirectories = [fonts];};
                # Qt's GLX client finds Mesa's software renderer here (no /run/opengl-driver).
                LD_LIBRARY_PATH = "${pkgs.mesa}/lib:${pkgs.libglvnd}/lib";
                LIBGL_DRIVERS_PATH = "${pkgs.mesa}/lib/dri";
                __EGL_VENDOR_LIBRARY_DIRS = "${pkgs.mesa}/share/glvnd/egl_vendor.d";
            }
            // lib.optionalAttrs (plugins != null) {GALLERY_PLUGINS = pluginExamples plugins;}) ''
            export HOME=$TMPDIR
            ${lib.concatMapStrings (scheme:
                lib.concatMapStrings (job: ''
                    GALLERY_CELLS=1 GALLERY_THEME=${themeFile scheme} SPECTRA_FONT_DIR=${fonts} GALLERY_SCALE=${toString (job.scale or 1)} \
                      GALLERY_TIMEOUT=${toString (timeoutFor job)} \
                      bash ${src}/tools/gallery/render.sh $out/${scheme} ${job.style} ${lib.concatStringsSep "," job.pages}
                '')
                jobs)
            schemes}
        ''
