# The recommended binds and layer rules, each a default `hyprland.binds`/`layerRules` can drop or replace.
{
    config,
    lib,
    ...
}: let
    cfg = config.programs.spectra;
    global = g: {global = g;};
    lockedGlobal = g: {
        global = g;
        locked = true;
    };
    repeatGlobal = g: {
        global = g;
        locked = true;
        repeating = true;
    };

    binds =
        {
            "SUPER + SPACE" = global "spectra:launcher";
            "SUPER + N" = global "spectra:history";
            "SUPER + W" = global "spectra:wallpaper";
            # SUPER + W (167's pick) is the wallpaper picker here.
            "SUPER + ALT + W" = global "spectra:dock";
            "SUPER + BACKSPACE" = global "spectra:lock";
            "SUPER + SHIFT + S" = global "spectra:screenshot";
            "CTRL + SUPER + R" = {exec = "spectra record";};
            "XF86MonBrightnessUp" = lockedGlobal "spectra:brightness_up";
            "XF86MonBrightnessDown" = lockedGlobal "spectra:brightness_down";
            "XF86KbdBrightnessUp" = lockedGlobal "spectra:kbd_brightness_up";
            "XF86KbdBrightnessDown" = lockedGlobal "spectra:kbd_brightness_down";
            "XF86AudioPlay" = lockedGlobal "spectra:media_toggle";
            "XF86AudioNext" = lockedGlobal "spectra:media_next";
            "XF86AudioPrev" = lockedGlobal "spectra:media_prev";
            "XF86AudioRaiseVolume" = repeatGlobal "spectra:volume_up";
            "XF86AudioLowerVolume" = repeatGlobal "spectra:volume_down";
            "XF86AudioMute" = lockedGlobal "spectra:volume_mute";
            "XF86AudioMicMute" = lockedGlobal "spectra:mic_mute";
        }
        // lib.optionalAttrs (cfg.music.enable or false) {"SUPER + M" = global "spectra:music";}
        // lib.optionalAttrs (cfg.home.enable or false) {"SUPER + H" = global "spectra:home";};

    # Windows that move by themselves, mapped only while shown (148).
    rules = lib.genAttrs [
        "spectra-launcher"
        "spectra-area-picker"
        "spectra-bar-popout"
        "spectra-notifications"
        "spectra-osd"
        "spectra-stats"
        "spectra-dock"
        "spectra-dock-zone"
        "spectra-toast"
    ] (_: {no_anim = true;});
in {
    programs.spectra.hyprland = {
        binds = lib.mapAttrs (_: lib.mkDefault) binds;
        layerRules = lib.mapAttrs (_: lib.mkDefault) rules;
    };
}
