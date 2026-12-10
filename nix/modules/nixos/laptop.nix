# programs.spectra.laptop: the system services the battery, power profiles, backlight and lid need.
{
    config,
    lib,
    pkgs,
    ...
}: let
    top = config.programs.spectra;
    cfg = top.laptop;
    piece = description:
        lib.mkOption {
            type = lib.types.bool;
            default = cfg.enable;
            defaultText = lib.literalExpression "config.programs.spectra.laptop.enable";
            inherit description;
        };
    # Both refuse to run beside power-profiles-daemon (nixpkgs asserts it).
    otherTuner = config.services.tlp.enable || config.services.auto-cpufreq.enable;
    chmod = dir: ''RUN+="${pkgs.coreutils}/bin/chgrp video /sys/class/${dir}/%k/brightness", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/${dir}/%k/brightness"'';
in {
    options.programs.spectra.laptop = {
        enable = lib.mkEnableOption ''
            the laptop preset: UPower, power-profiles-daemon, a writable
            backlight and logind's lid settings, so the battery entry, the power profiles and the
            brightness keys work. Each piece is its own option below'';
        upower.enable = piece ''
            Turn on `services.upower`: the battery's percent, time left and
            the AC line for `state.power`, the bar's battery and the lock card.'';
        powerProfiles.enable = piece ''
            Turn on `services.power-profiles-daemon`, so the battery popout,
            the launcher and the reactions can switch performance, balanced
            and power-saver. Left off while `services.tlp` or
            `services.auto-cpufreq` is on: they conflict with it.'';
        backlight.enable = piece ''
            A udev rule that gives the `video` group write access to the panel's
            backlight and the keyboard backlight, and adds the users in
            `programs.spectra.users` to that group, so the brightness keys work
            without root.'';
        lid.enable = piece ''
            logind's lid settings for Spectra's lid handling (`[lid]`): suspend
            when the lid closes on battery or AC, ignore it when docked (another
            screen on), so Spectra turns the panel off and moves its
            workspaces instead; closed alone Spectra locks first.'';
    };

    config = lib.mkMerge [
        (lib.mkIf cfg.upower.enable {services.upower.enable = lib.mkDefault true;})
        (lib.mkIf (cfg.powerProfiles.enable && !otherTuner) {
            services.power-profiles-daemon.enable = lib.mkDefault true;
        })
        (lib.mkIf cfg.lid.enable {
            services.logind.settings.Login = {
                HandleLidSwitch = lib.mkDefault "suspend";
                HandleLidSwitchExternalPower = lib.mkDefault "suspend";
                HandleLidSwitchDocked = lib.mkDefault "ignore";
            };
        })
        (lib.mkIf cfg.backlight.enable {
            services.udev.extraRules = ''
                ACTION=="add", SUBSYSTEM=="backlight", ${chmod "backlight"}
                ACTION=="add", SUBSYSTEM=="leds", KERNEL=="*kbd_backlight*", ${chmod "leds"}
            '';
            # Group members, as brightness.nix does: users may be derived from config.users.users.
            users.groups.video.members = top.users;
        })
    ];
}
