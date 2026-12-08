# programs.spectra.hyprland: binds and layer rules as data, written to ~/.config/spectra/hyprland.lua only (never the user's hyprland.lua).
{
    config,
    lib,
    ...
} @ args: let
    cfg = config.programs.spectra;
    h = cfg.hyprland;
    t = lib.types;
    out = import ./lua.nix {inherit lib h;};

    bindType = t.submodule {
        options = {
            global = lib.mkOption {
                type = t.nullOr t.str;
                default = null;
                example = "spectra:history";
                description = "A Hyprland global shortcut Spectra answers (`hl.dsp.global`).";
            };
            exec = lib.mkOption {
                type = t.nullOr t.str;
                default = null;
                example = "spectra record";
                description = "A command to run instead (`hl.dsp.exec_cmd`).";
            };
            locked = lib.mkOption {
                type = t.bool;
                default = false;
                description = "Also while the session is locked.";
            };
            repeating = lib.mkOption {
                type = t.bool;
                default = false;
                description = "Repeats while the key is held (the volume keys).";
            };
        };
    };
in {
    options.programs.spectra.hyprland = {
        enable = lib.mkEnableOption ''
            ~/.config/spectra/hyprland.lua with Spectra's binds and layer rules
            (your own hyprland.lua loads it; nothing else is changed)'';

        binds = lib.mkOption {
            type = t.attrsOf (t.nullOr bindType);
            default = {};
            example = lib.literalExpression ''{ "SUPER + N" = null; "SUPER + A" = { global = "spectra:history"; }; }'';
            description = ''
                Binds by `hl.bind`'s key string, on top of the recommended ones
                (launcher, history, wallpaper, lock, screenshot, record, brightness,
                volume and media keys; music and home when enabled). `null` drops
                one.
            '';
        };

        superTap = lib.mkOption {
            type = t.bool;
            default = false;
            description = ''
                Tapping SUPER alone toggles the launcher (two binds on `SUPER_L`). Off
                by default: Hyprland then consumes a bare SUPER press. When and how
                long a tap may be: `settings.launcher.super_tap`.
            '';
        };

        gestures = {
            enable = lib.mkOption {
                type = t.bool;
                # Home Manager inside NixOS: on with the laptop preset.
                default = args.osConfig.programs.spectra.laptop.enable or false;
                defaultText = lib.literalExpression "osConfig.programs.spectra.laptop.enable or false";
                description = ''
                    Touchpad gestures (`hl.gesture`): a sideways swipe switches
                    workspaces, up opens the launcher (`spectra:launcher`), down the
                    notification history (`spectra:history`). On by default with the
                    NixOS laptop preset (`programs.spectra.laptop.enable`).
                '';
            };
            fingers = lib.mkOption {
                type = t.ints.between 2 9;
                default = 3;
                description = "How many fingers the gestures take.";
            };
        };

        extraLua = lib.mkOption {
            type = t.lines;
            default = "";
            description = "Lua appended to the file (theming adds its colour line, 116).";
        };

        layerRules = lib.mkOption {
            type = t.attrsOf (t.nullOr (t.attrsOf t.anything));
            default = {};
            example = lib.literalExpression ''{ spectra-launcher = null; }'';
            description = ''
                Layer rules by namespace, on top of the recommended ones (no
                Hyprland animation over the windows that move by themselves and
                map only while shown: launcher, area picker, bar popout,
                notification history, OSD, stats panel, docks, the dock pill). `null` drops one.
            '';
        };

        settings = lib.mkOption {
            type = t.attrsOf t.anything;
            readOnly = true;
            description = ''
                The same binds and rules in home-manager's Lua shape. To use them:
                `wayland.windowManager.hyprland.settings = config.programs.spectra.hyprland.settings;`
            '';
            default = out.settings;
            defaultText = lib.literalMD "the binds and layer rules above";
        };

        file = lib.mkOption {
            type = t.str;
            readOnly = true;
            default = out.file;
            defaultText = lib.literalMD "the generated Lua";
            description = "The text of ~/.config/spectra/hyprland.lua.";
        };
    };

    config = lib.mkIf (cfg.shell.enable && h.enable) {
        xdg.configFile."spectra/hyprland.lua".text = out.file;
    };
}
