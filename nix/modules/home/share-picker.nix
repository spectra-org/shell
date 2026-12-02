# programs.spectra.sharePicker: Spectra's screen-share picker as xdg-desktop-portal-hyprland's custom picker.
# Works without the shell's module (then the spectra package is built for the picker alone).
{
    config,
    lib,
    pkgs,
    ...
}: let
    cfg = config.programs.spectra;
    s = cfg.sharePicker;
in {
    options.programs.spectra.sharePicker = {
        enable = lib.mkEnableOption ''
            Spectra's share picker for xdg-desktop-portal-hyprland: writes
            ~/.config/hypr/xdph.conf with `screencopy:custom_picker_binary` set to
            it. Off by default, as that file may be yours already: then add the
            line with `binary` yourself. xdph reads the file only when it starts
            (restart xdg-desktop-portal-hyprland once). Its own settings:
            `[sharing.picker]` in `shell.settings`'';

        allowRestoreByDefault = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = ''
                xdph's `screencopy:allow_token_by_default`: "Allow restore" starts on
                (with `[sharing.picker] restore = "xdph"`, the default).'';
        };

        extraConfig = lib.mkOption {
            type = lib.types.lines;
            default = "";
            example = "max_fps = 60";
            description = "More lines inside xdph.conf's `screencopy { }` block.";
        };

        binary = lib.mkOption {
            type = lib.types.str;
            readOnly = true;
            # A link each switch updates: xdph reads its config only at start, so a store path would keep the old picker until it restarts.
            default = "${config.xdg.dataHome}/spectra/bin/spectra-share-picker";
            defaultText = lib.literalExpression ''"''${config.xdg.dataHome}/spectra/bin/spectra-share-picker"'';
            description = ''
                The picker, for an xdph.conf you write yourself (a stable link to the package's picker, so
                a new build needs no xdph restart):
                `screencopy { custom_picker_binary = <this> }`.'';
        };
    };

    config = lib.mkMerge [
        (lib.mkIf ((cfg.shell.enable or false) || s.enable) {
            xdg.dataFile."spectra/bin/spectra-share-picker".source = "${cfg.shell.package or (pkgs.callPackage ../../package.nix {})}/bin/spectra-share-picker";
        })
        (lib.mkIf s.enable {
            xdg.configFile."hypr/xdph.conf".text = ''
                screencopy {
                    custom_picker_binary = ${s.binary}
                    allow_token_by_default = ${lib.boolToString s.allowRestoreByDefault}
                ${lib.optionalString (s.extraConfig != "") (lib.concatMapStrings (l: "    ${l}\n") (lib.splitString "\n" (lib.removeSuffix "\n" s.extraConfig)))}}
            '';
        })
    ];
}
