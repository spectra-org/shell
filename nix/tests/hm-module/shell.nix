# The shell: its unit, config.toml and its checks, the share picker.
t: let
    inherit (t) lib pkgs nc cfg evalWith vals marker;
    cfgEmpty = evalWith {shell.settings = {};};
    services = cfg.systemd.user.services;
    svc = services.spectra;
    exec = nc svc.Service.ExecStart;

    # A typo and a value out of range fail evaluation; extraSettings is raw.
    typo = builtins.tryEval (evalWith {shell.settings.bar.lok = "x";}).xdg.configFile."spectra/config.toml".source.drvPath;
    range = builtins.tryEval (evalWith {shell.settings.weather.refresh_min = 5;}).xdg.configFile."spectra/config.toml".source.drvPath;
    valid = builtins.tryEval (evalWith {shell.settings.weather.refresh_min = 15;}).xdg.configFile."spectra/config.toml".source.drvPath;
    extra = evalWith {
        shell.settings.bar.entries = ["clock"];
        shell.extraSettings.bar.new_key = 1;
    };
    extraToml = vals extra.programs.spectra.shell;
    storeSecret = evalWith {
        calendar = {
            enable = true;
            settings.accounts = [
                {
                    name = "a";
                    url = "https://x";
                    password_file = "${pkgs.hello}/pw";
                }
            ];
        };
    };
    # [polkit] enable asserts against another agent (polkit-gnome, hyprpolkitagent).
    pkAgent = gnome: let
        c = t.hm [
            {options.services.polkit-gnome.enable = lib.mkEnableOption "polkit-gnome";}
            {
                services.polkit-gnome.enable = gnome;
                programs.spectra = {
                    shell.enable = true;
                    advanced.checkConfig = false;
                    shell.settings.polkit.enable = true;
                };
            }
        ];
    in
        lib.all (a: a.assertion) c.assertions;
    # Plugins: programs.spectra.plugins becomes [plugins.<name>]; command modules are bar.custom.
    withPlugins =
        vals
        (evalWith {
            plugins.ws-windows = {
                src = ../../../docs/examples/plugins/ws-windows;
                widget.position = "top-left";
                settings.max = 5;
            };
            plugins.vpnd = {
                exec = "${pkgs.hello}/bin/hello";
                on_demand = true;
            };
            shell.settings.bar = {
                entries = ["custom:vpn" "clock"];
                custom = [
                    {
                        name = "vpn";
                        exec = "vpn-ctl status";
                        mode = "stream";
                    }
                ];
            };
        }).programs.spectra.shell;
    unmanaged = evalWith {
        music.enable = true;
        advanced.services.manage = false;
    };

    # The share picker: xdph.conf only when asked.
    spText =
        (evalWith {
            sharePicker = {
                enable = true;
                allowRestoreByDefault = false;
                extraConfig = "max_fps = 60";
            };
        }).xdg.configFile."hypr/xdph.conf".text;
in
    assert lib.assertMsg (withPlugins.plugins.vpnd.exec == "${pkgs.hello}/bin/hello" && withPlugins.plugins.vpnd.on_demand && !(withPlugins.plugins.vpnd ? src)) "a process plugin: ${builtins.toJSON withPlugins.plugins.vpnd}";
    assert lib.assertMsg (withPlugins.plugins.ws-windows.settings.max == 5 && lib.hasInfix "-spectra-plugin-ws-windows" withPlugins.plugins.ws-windows.src && withPlugins.plugins.ws-windows.widget.position == "top-left") "programs.spectra.plugins (src checked by spectra plugin check): ${builtins.toJSON withPlugins.plugins}";
    assert lib.assertMsg ((builtins.head withPlugins.bar.custom).mode == "stream") "bar.custom: ${builtins.toJSON withPlugins.bar}";
    assert lib.assertMsg (lib.hasInfix "custom_picker_binary = /home/u/.local/share/spectra/bin/spectra-share-picker" spText) "xdph.conf names the stable link, not a store path: ${spText}";
    assert lib.assertMsg (lib.hasSuffix "/bin/spectra-share-picker" (toString cfg.xdg.dataFile."spectra/bin/spectra-share-picker".source)) "the stable picker link follows the package";
    assert lib.assertMsg (lib.hasInfix "allow_token_by_default = false" spText && lib.hasInfix "    max_fps = 60\n}" spText) "xdph.conf settings: ${spText}";
    assert lib.assertMsg (!(cfg.xdg.configFile ? "hypr/xdph.conf")) "xdph.conf written without sharePicker.enable";
    assert lib.assertMsg (builtins.attrNames services == ["spectra"]) "expected exactly one service 'spectra', got ${toString (builtins.attrNames services)}";
    assert lib.assertMsg (lib.hasInfix "/bin/spectra shell" exec) "ExecStart is not spectra shell: ${exec}";
    assert lib.assertMsg (lib.hasInfix "--qs ${nc "${marker}"}/bin/qs" exec) "ExecStart lacks consumer quickshell marker: ${exec}";
    assert lib.assertMsg (!(lib.hasInfix (nc "${pkgs.quickshell}") exec)) "ExecStart uses flake quickshell: ${exec}";
    assert lib.assertMsg (svc.Service.Type == "exec" && svc.Service.Restart == "on-failure" && svc.Service.RestartSec == "5s") "Type/Restart/RestartSec wrong";
    assert lib.assertMsg (lib.elem "QT_QPA_PLATFORM=wayland" svc.Service.Environment) "env lacks QT_QPA_PLATFORM";
    assert lib.assertMsg (lib.elem "SPECTRA_DESIGN=minimal" svc.Service.Environment) "env lacks SPECTRA_DESIGN=minimal";
    assert lib.assertMsg (lib.elem "SPECTRA_SERVICES=systemd" svc.Service.Environment) "env lacks SPECTRA_SERVICES=systemd";
    assert lib.assertMsg (svc.Service.KillMode == "process") "KillMode must be process";
    assert lib.assertMsg (svc.Unit ? X-Restart-Triggers) "lacks X-Restart-Triggers";
    assert lib.assertMsg (!(cfgEmpty.systemd.user.services.spectra.Unit ? X-Restart-Triggers)) "empty settings still has restart triggers";
    assert lib.assertMsg (svc.Install.WantedBy == ["graphical-session.target"]) "WantedBy";
    assert lib.assertMsg (cfg.systemd.user.targets.spectra-signed-in.Unit.PartOf == ["graphical-session.target"]) "spectra-signed-in.target is part of the session";
    assert lib.assertMsg ((vals cfg.programs.spectra.shell).monitors.comms == "DP-3") "config.toml lacks comms = DP-3";
    assert lib.assertMsg (!(cfgEmpty.xdg.configFile ? "spectra/config.toml")) "empty settings still wrote config.toml";
    assert lib.assertMsg (map (p: p.pname or "") cfg.home.packages == ["spectra"]) "the shell alone installs spectra only";
    assert lib.assertMsg valid.success "the control: a valid value evaluates";
    assert lib.assertMsg (!typo.success) "a typo in settings must fail";
    assert lib.assertMsg (!range.success) "weather.refresh_min = 5 is out of range (15-360)";
    assert lib.assertMsg (extraToml.bar
        == {
            entries = ["clock"];
            new_key = 1;
        }) "extraSettings merges raw keys";
    assert lib.assertMsg (lib.length storeSecret.warnings == 1 && lib.hasInfix "calendar.settings.accounts.0.password_file" (lib.head storeSecret.warnings)) "a store path secret warns: ${toString storeSecret.warnings}";
    assert lib.assertMsg (pkAgent false && !(pkAgent true)) "[polkit] enable fails next to services.polkit-gnome";
    assert lib.assertMsg (builtins.attrNames unmanaged.systemd.user.services == ["spectra"] && !(unmanaged.systemd.user.sessionVariables ? SPECTRA_SERVICES)) "services.manage = false: no app units"; ""
