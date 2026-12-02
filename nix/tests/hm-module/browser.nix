# The browser extension's host: through zen-browser's module or in ~/.mozilla; the add-on rescan step.
t: let
    inherit (t) lib pkgs cfg hm;
    fakeHost = (pkgs.runCommand "spectra-browser" {} "mkdir -p $out").overrideAttrs {
        passthru = {
            version = "9.9.9";
            addonId = "browser@spectra-org.github.io";
        };
    };
    # With zen-browser's module (a stand-in for its options).
    browserWith = zen:
        hm [
            {
                options.programs.zen-browser = {
                    enable = lib.mkEnableOption "zen";
                    nativeMessagingHosts = lib.mkOption {
                        type = lib.types.listOf lib.types.package;
                        default = [];
                    };
                };
            }
            {
                programs.zen-browser.enable = zen;
                programs.spectra.vault.browser = {
                    enable = true;
                    package = fakeHost;
                };
            }
        ];
    browserZen = browserWith true;
    browserBare = browserWith false;
    refreshScript = pkgs.callPackage ((import ../../sources.nix).vault + "/browser/nix/refresh-addon-state.nix") {};
in
    assert lib.assertMsg (browserZen.programs.zen-browser.nativeMessagingHosts == [fakeHost] && browserZen.home.file == {}) "browser: the host through zen-browser's module";
    assert lib.assertMsg (browserBare.programs.zen-browser.nativeMessagingHosts == [] && browserBare.home.file.".mozilla/native-messaging-hosts/spectra_browser.json".source == "${fakeHost}/lib/mozilla/native-messaging-hosts/spectra_browser.json") "browser: the host in ~/.mozilla without a browser module";
    assert lib.assertMsg (cfg.home.file == {}) "browser: nothing unless enabled";
    assert lib.assertMsg (browserZen.home.activation ? spectraBrowserRefresh && !(cfg.home.activation ? spectraBrowserRefresh)) "browser: the add-on rescan step only when enabled"; ''
        # The browser's rescan step: drops addonStartup.json.lz4 only in profiles
        # whose xpi link changed, leaves the rest alone, a no-op the second time.
        h=$(mktemp -d); st=$h/state; mkdir -p $h/p/a/extensions $h/p/b/extensions $h/p/c $h/s
        echo one > $h/s/one.xpi; echo two > $h/s/two.xpi; echo other > $h/s/other.xpi
        ln -s $h/s/one.xpi $h/p/a/extensions/browser@spectra-org.github.io.xpi
        ln -s $h/s/one.xpi $h/p/b/extensions/browser@spectra-org.github.io.xpi
        for d in a b c; do touch $h/p/$d/addonStartup.json.lz4 $h/p/$d/extensions.json; done
        ${refreshScript} $st browser@spectra-org.github.io $h/p $h/none
        [ ! -e $h/p/a/addonStartup.json.lz4 ] && [ ! -e $h/p/b/addonStartup.json.lz4 ]
        [ -e $h/p/c/addonStartup.json.lz4 ]
        touch $h/p/a/addonStartup.json.lz4 $h/p/b/addonStartup.json.lz4
        ${refreshScript} $st browser@spectra-org.github.io $h/p
        [ -e $h/p/a/addonStartup.json.lz4 ] && [ -e $h/p/b/addonStartup.json.lz4 ]
        ln -sf $h/s/two.xpi $h/p/a/extensions/browser@spectra-org.github.io.xpi
        ${refreshScript} $st browser@spectra-org.github.io $h/p
        [ ! -e $h/p/a/addonStartup.json.lz4 ] && [ -e $h/p/b/addonStartup.json.lz4 ]
        [ -e $h/p/a/extensions.json ] && [ -e $h/p/c/addonStartup.json.lz4 ]
    ''
