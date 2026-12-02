# The typed example (docs/examples/home.nix): its files' values, its units, no warnings.
t: let
    inherit (t) lib example vals;
    exToml = vals example.programs.spectra.shell;
    exMusic = vals example.programs.spectra.music;
    exCalendar = vals example.programs.spectra.calendar;
    exHome = vals example.programs.spectra.home;
in
    assert lib.assertMsg (exToml.bar.tray.groups
        == [
            {
                name = "chat";
                items = ["vesktop" "signal-desktop" "zapzap" "teams-for-linux" "element-desktop"];
            }
        ]) "example: bar.tray.groups";
    assert lib.assertMsg (exToml.bar.audio
        == {
            step = 0.05;
            max = 1.5;
        }) "example: floats survive";
    assert lib.assertMsg (!(exToml.bar ? look) && !(exToml ? gaming)) "example: unset keys stay out of the TOML";
    assert lib.assertMsg (exToml.wallpaper.modes.sharing == "bluegalaxy.jpg" && exToml.sharing.indicator.frame) "example: nested tables";
    assert lib.assertMsg (!(exCalendar ? accounts) && !(exMusic ? accounts) && exMusic.lyrics.online) "example: no accounts in calendar.toml / music.toml (106: they live in the app)";
    assert lib.assertMsg (exHome.area == "bedroom" && !(exHome ? url) && !exHome.entities.show_unavailable) "example: home.toml";
    assert lib.assertMsg (lib.sort lib.lessThan (builtins.attrNames example.systemd.user.services) == ["spectra" "spectra-calendar" "spectra-home" "spectra-music"]) "example: one unit per piece";
    assert lib.assertMsg (example.warnings == []) "example: no warnings: ${toString example.warnings}"; ""
