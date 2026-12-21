# The apps (music, calendar, home) alone and with the shell; every exported part alone.
t: let
    inherit (t) lib cfg evalWith vals hm alone appHome;
    musicOnly = hm [
        {
            programs.spectra.music = {
                enable = true;
                settings.place = "float";
            };
        }
    ];
    musicPkgs = map (p: p.pname or "") musicOnly.home.packages;
    calendarOnly = hm [
        {
            programs.spectra.calendar = {
                enable = true;
                settings.refresh_min = 30;
            };
        }
    ];
    calendarPkgs = map (p: p.pname or "") calendarOnly.home.packages;
    withCalendar = evalWith {calendar.enable = true;};
    withMusic = evalWith {music.enable = true;};
    # The home app: alone, and with the shell (the shell then wraps it).
    homeOnly = hm [
        {
            programs.spectra.home = {
                enable = true;
                settings.area = "office";
            };
        }
    ];
    homePkgs = map (p: p.pname or "") homeOnly.home.packages;
    withHome = evalWith {home.enable = true;};

    # Each part's own module, without the rest (125 U1): it evaluates and
    # installs only itself.
    aloneApps = lib.genAttrs ["music" "calendar" "home" "vault" "theming" "files" "connect"] (n: alone (appHome n) {${n}.enable = true;});
    aloneBrowser = alone (appHome "browser") {vault.browser.enable = true;};
    aloneSharePicker = alone ../../modules/home/share-picker.nix {sharePicker.enable = true;};
    aloneShell = alone t.shell {
        shell.enable = true;
        advanced.checkConfig = false;
        hyprland.enable = true;
        gaming.packages = [t.pkgs.hello];
    };
    # A part imported next to everything is the same module (as the flake exports them, by path).
    together = hm [
        {imports = [t.shell (appHome "music") (appHome "vault")];}
        {programs.spectra.vault.enable = true;}
    ];
    aloneOk = lib.all (n: let
        c = aloneApps.${n};
    in
        lib.elem "spectra-${n}" (map (p: p.pname or "") c.home.packages)
        && !(lib.any (p: (p.pname or "") == "spectra") c.home.packages))
    (builtins.attrNames aloneApps);
in
    assert lib.assertMsg aloneOk "every app's own module evaluates alone and installs only its package";
    assert lib.assertMsg (builtins.attrNames aloneApps.music.systemd.user.services == ["spectra-music"] && aloneApps.vault.systemd.user.services.spectra-vault.Install.WantedBy == ["graphical-session.target"]) "apps alone bring their own units";
    assert lib.assertMsg (aloneBrowser.home.file != {}) "the browser host's module evaluates alone";
    assert lib.assertMsg (lib.hasInfix "/bin/spectra-share-picker" aloneSharePicker.xdg.configFile."hypr/xdph.conf".text) "the share picker's module works alone";
    assert lib.assertMsg (!(aloneShell.programs.spectra ? music) && lib.elem "spectra" (map (p: p.pname or "") aloneShell.home.packages) && builtins.attrNames aloneShell.systemd.user.services == ["spectra"] && aloneShell.xdg.configFile ? "spectra/hyprland.lua" && aloneShell.programs.spectra.shell.package.passthru.spectra-vault == null) "the shell's module alone: no app, its own unit, Hyprland file and gaming";
    assert lib.assertMsg (builtins.attrNames together.systemd.user.services == ["spectra-vault"]) "a part next to the full module: no second copy";
    assert lib.assertMsg (musicPkgs == ["spectra-music"]) "music alone installs spectra-music only: ${toString musicPkgs}";
    assert lib.assertMsg (builtins.attrNames musicOnly.systemd.user.services == ["spectra-music"]) "music alone adds only its own unit";
    assert lib.assertMsg (lib.hasSuffix "/bin/spectra-music serve --take-over" musicOnly.systemd.user.services.spectra-music.Service.ExecStart) "music unit runs serve --take-over";
    # App units start on use (the daemon, the app, the CLI), never pulled in at login.
    assert lib.assertMsg (lib.all (u: !(u ? Install)) [musicOnly.systemd.user.services.spectra-music calendarOnly.systemd.user.services.spectra-calendar homeOnly.systemd.user.services.spectra-home]) "app units have no [Install]: started on use";
    # A switch to a new music package reloads (hand-over, playback goes on).
    assert lib.assertMsg (let m = musicOnly.systemd.user.services.spectra-music; in m.Unit.X-SwitchMethod == "reload" && lib.hasSuffix "/bin/spectra-music handover" m.Service.ExecReload && m.Service.NotifyAccess == "all") "music unit reloads into a hand-over";
    assert lib.assertMsg (musicOnly.systemd.user.sessionVariables.SPECTRA_SERVICES == "systemd") "managed services set SPECTRA_SERVICES";
    assert lib.assertMsg ((vals musicOnly.programs.spectra.music).place == "float") "music.toml lacks place";
    assert lib.assertMsg (!(cfg.xdg.configFile ? "spectra/music.toml")) "no music.toml without music settings";
    assert lib.assertMsg (calendarPkgs == ["spectra-calendar"]) "calendar alone installs spectra-calendar only: ${toString calendarPkgs}";
    assert lib.assertMsg (builtins.attrNames calendarOnly.systemd.user.services == ["spectra-calendar"]) "calendar alone adds only its own unit";
    assert lib.assertMsg ((vals calendarOnly.programs.spectra.calendar).refresh_min == 30) "calendar.toml lacks refresh_min";
    assert lib.assertMsg (!(cfg.xdg.configFile ? "spectra/calendar.toml")) "no calendar.toml without calendar settings";
    assert lib.assertMsg (cfg.programs.spectra.shell.package.passthru.spectra-music == null) "the shell alone leaves music out (the welcome and the bar showed it while off)";
    assert lib.assertMsg (withMusic.programs.spectra.shell.package.passthru.spectra-music != null) "music.enable puts spectra-music into the shell";
    assert lib.assertMsg (cfg.programs.spectra.shell.package.passthru.spectra-calendar == null) "the shell alone leaves the calendar out";
    assert lib.assertMsg (withCalendar.programs.spectra.shell.package.passthru.spectra-calendar != null) "calendar.enable puts spectra-calendar into the shell";
    assert lib.assertMsg (homePkgs == ["spectra-home"]) "home alone installs spectra-home only: ${toString homePkgs}";
    assert lib.assertMsg (builtins.attrNames homeOnly.systemd.user.services == ["spectra-home"]) "home alone adds only its own unit";
    assert lib.assertMsg ((vals homeOnly.programs.spectra.home).area == "office") "home.toml lacks area";
    assert lib.assertMsg (!(cfg.xdg.configFile ? "spectra/home.toml")) "no home.toml without home settings";
    assert lib.assertMsg (cfg.programs.spectra.shell.package.passthru.spectra-home == null) "the shell alone leaves home out";
    assert lib.assertMsg (withHome.programs.spectra.shell.package.passthru.spectra-home != null) "home.enable puts spectra-home into the shell";
    assert lib.assertMsg (!(withHome.xdg.configFile ? "spectra/hyprland.lua")) "hyprland helper must be off by default"; ""
