# The shell as the session's polkit agent ([polkit] enable): no second agent beside it.
{
    config,
    lib,
    ...
}: let
    sh = config.programs.spectra.shell;
    on = sh.enable && (sh.settings.polkit.enable or null) == true;
    other = name: config.services.${name}.enable or false;
in {
    config = lib.mkIf on {
        assertions = [
            {
                assertion = !(other "polkit-gnome") && !(other "hyprpolkitagent");
                message = ''
                    programs.spectra.shell.settings.polkit.enable makes the shell the session's polkit
                    agent, and polkit allows one per session: turn off services.polkit-gnome and
                    services.hyprpolkitagent (and any polkit agent unit of your own).
                '';
            }
        ];
    };
}
