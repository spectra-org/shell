# programs.spectra.hyprland: the generated Lua and home-manager's Lua shape.
t: let
    inherit (t) lib cfg evalWith example;
    exLua = example.xdg.configFile."spectra/hyprland.lua".text;
    exHypr = example.programs.spectra.hyprland.settings;
    fillLua =
        (evalWith {
            hyprland.enable = true;
            hyprland.binds."SUPER + SHIFT + P".global = "spectra:passwords_fill";
        }).xdg.configFile."spectra/hyprland.lua".text;
    gestHypr =
        (evalWith {
            hyprland.enable = true;
            hyprland.gestures.enable = true;
        }).programs.spectra.hyprland;
    # Home Manager inside NixOS with the laptop preset: gestures on by default.
    laptopHypr =
        (lib.evalModules {
            modules = [t.stubs.hm t.home {_module.args.pkgs = t.pkgs;}];
            specialArgs.osConfig.programs.spectra.laptop.enable = true;
        }).config.programs.spectra.hyprland;
    tapHypr =
        (evalWith {
            hyprland.enable = true;
            hyprland.superTap = true;
        }).programs.spectra.hyprland;
in
    assert lib.assertMsg (lib.hasInfix ''hl.bind("SUPER + N", hl.dsp.global("spectra:history"), { description = "spectra:history" })'' exLua) "lua: history bind: ${exLua}";
    assert lib.assertMsg (lib.hasInfix ''hl.bind("SUPER + ALT + W", hl.dsp.global("spectra:dock"), { description = "spectra:dock" })'' exLua) "lua: dock bind: ${exLua}";
    assert lib.assertMsg (lib.hasInfix ''hl.bind("SUPER + SHIFT + P", hl.dsp.global("spectra:passwords_fill"), { description = "spectra:passwords_fill", release = true })'' fillLua) "lua: passwords_fill binds on release: ${fillLua}";
    assert lib.assertMsg (lib.hasInfix ''hl.bind("XF86MonBrightnessUp", hl.dsp.global("spectra:brightness_up"), { description = "spectra:brightness_up", locked = true })'' exLua) "lua: locked bind";
    assert lib.assertMsg (lib.hasInfix ''hl.bind("XF86KbdBrightnessUp", hl.dsp.global("spectra:kbd_brightness_up"), { description = "spectra:kbd_brightness_up", locked = true })'' exLua) "lua: keyboard backlight bind";
    assert lib.assertMsg (lib.hasInfix ''hl.bind("XF86AudioRaiseVolume", hl.dsp.global("spectra:volume_up"), { description = "spectra:volume_up", locked = true, repeating = true })'' exLua) "lua: repeating volume bind";
    assert lib.assertMsg (lib.any (b:
        lib.head b._args
        == "XF86AudioMute"
        && lib.last b._args
        == {
            description = "spectra:volume_mute";
            locked = true;
        })
    exHypr.bind) "hyprland.settings: volume_mute flags";
    assert lib.assertMsg (lib.hasInfix ''hl.bind("SUPER + M", hl.dsp.global("spectra:music"), { description = "spectra:music" })'' exLua) "lua: music bind when music is on";
    assert lib.assertMsg (lib.hasInfix ''hl.layer_rule({ match = { namespace = "spectra-launcher" }, no_anim = true })'' exLua) "lua: layer rule";
    assert lib.assertMsg (lib.all (ns: lib.hasInfix ''namespace = "${ns}" }, no_anim = true'' exLua) ["spectra-bar-popout" "spectra-notifications" "spectra-osd" "spectra-stats" "spectra-dock" "spectra-dock-zone"]) "lua: no_anim for the windows mapped only while shown";
    assert lib.assertMsg (lib.any (b: lib.head b._args == "SUPER + N") exHypr.bind && lib.any (r: r.match.namespace == "spectra-area-picker") exHypr.layer_rule) "hyprland.settings";
    assert lib.assertMsg (!(cfg.xdg.configFile ? "spectra/hyprland.lua")) "no hyprland.lua unless enabled";
    assert lib.assertMsg (lib.hasInfix ''hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })'' gestHypr.file && lib.hasInfix ''hl.gesture({ fingers = 3, direction = "up", action = function() hl.dispatch(hl.dsp.global("spectra:launcher")) end })'' gestHypr.file && lib.hasInfix ''direction = "down"'' gestHypr.file) "lua: the touchpad gestures: ${gestHypr.file}";
    assert lib.assertMsg (lib.length gestHypr.settings.gesture == 3) "hyprland.settings: the gestures";
    assert lib.assertMsg (!(lib.hasInfix "hl.gesture" exLua) && !(exHypr ? gesture)) "no gestures without the laptop preset or gestures.enable";
    assert lib.assertMsg laptopHypr.gestures.enable "gestures on with osConfig's laptop preset";
    assert lib.assertMsg (lib.hasInfix ''hl.bind("SUPER_L", hl.dsp.global("spectra:launcher_tap_down"), { description = "spectra:launcher_tap_down", non_consuming = true })'' tapHypr.file && lib.hasInfix ''hl.bind("SUPER_L", hl.dsp.global("spectra:launcher_tap"), { description = "spectra:launcher_tap", release = true })'' tapHypr.file) "lua: the SUPER tap binds: ${tapHypr.file}";
    assert lib.assertMsg (lib.length (lib.filter (b: lib.head b._args == "SUPER_L") tapHypr.settings.bind)
        == 2
        && lib.any (b:
            lib.head b._args
            == "SUPER_L"
            && lib.last b._args
            == {
                description = "spectra:launcher_tap";
                release = true;
            })
        tapHypr.settings.bind) "hyprland.settings: the SUPER tap binds";
    assert lib.assertMsg (!(lib.hasInfix "SUPER_L" exLua) && !(lib.any (b: lib.head b._args == "SUPER_L") exHypr.bind)) "no SUPER tap binds unless superTap"; ""
