# The shell's systemd user unit. The apps' units come with their modules (spectra-org/kit/nix/modules/lib/app.nix):
# no [Install], they start on use (SPECTRA_SERVICES=systemd), never at login, where the
# keyring may still be locked; the vault is the exception (vault.autostart).
{
    config,
    lib,
    pkgs,
    ...
}: let
    cfg = config.programs.spectra;
    sh = cfg.shell;
    env = lib.optional cfg.advanced.services.manage "SPECTRA_SERVICES=systemd";
    exec = "${sh.package}/bin/spectra shell --qs ${cfg.advanced.quickshell}/bin/qs";
    # Prepended at each start: a later import-environment into the user manager can drop them,
    # and Environment= does not expand variables.
    dirs = lib.concatStringsSep ":" sh.dataDirs;
in {
    options.programs.spectra.shell.dataDirs = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        internal = true;
        description = "Directories the shell finds first in XDG_DATA_DIRS (e.g. theming's themed app icons).";
    };

    config = lib.mkIf sh.enable {
        systemd.user.services.spectra = {
            Unit =
                {
                    Description = "Spectra (daemon and Quickshell shell)";
                    After = ["graphical-session.target"];
                    PartOf = ["graphical-session.target"];
                }
                // lib.optionalAttrs (sh.configFile != null) {
                    X-Restart-Triggers = ["${sh.configFile}"];
                };
            Service = {
                Type = "exec";
                Restart = "on-failure";
                RestartSec = "5s";
                Environment =
                    ["QT_QPA_PLATFORM=wayland" "SPECTRA_DESIGN=${sh.design}"]
                    ++ env
                    # The daemon would start the vault otherwise.
                    ++ lib.optional ((cfg.vault.enable or false) && !(cfg.vault.autostart or true)) "SPECTRA_VAULT_AUTOSTART=0";
                ExecStart =
                    if sh.dataDirs == []
                    then exec
                    else "${pkgs.runtimeShell} -c 'XDG_DATA_DIRS=${dirs}\$\${XDG_DATA_DIRS:+:\$\$XDG_DATA_DIRS} exec ${exec}'";
                # `spectra shell` stops its own qs child on SIGTERM; a recording and
                # a detached music service must survive a restart.
                KillMode = "process";
            };
            Install.WantedBy = ["graphical-session.target"];
        };

        # Started by the vault's first unlock or by the daemon (welcome done, its timeout):
        # units that need a sign-in are WantedBy it; exec lines use `spectra after-unlock`.
        systemd.user.targets.spectra-signed-in.Unit = {
            Description = "Spectra: signed in (the vault unlocked or the welcome done)";
            After = ["graphical-session.target"];
            PartOf = ["graphical-session.target"];
        };
    };
}
