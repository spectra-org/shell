# The vault: alone and with the shell, its autostart, the autofill and its wrappers.
t: let
    inherit (t) lib pkgs cfg evalWith vals hm;
    vaultOnly = hm [
        {
            programs.spectra.vault = {
                enable = true;
                settings.clipboard.clear_s = 20;
            };
        }
    ];
    vaultPkgs = map (p: p.pname or "") vaultOnly.home.packages;
    # One switch writes `[passkeys] enable`; set explicitly, the setting wins.
    passkeysOn =
        vals
        (hm [
            {
                programs.spectra.vault = {
                    enable = true;
                    passkeys.enable = true;
                };
            }
        ]).programs.spectra.vault;
    passkeysMine =
        vals
        (hm [
            {
                programs.spectra.vault = {
                    enable = true;
                    passkeys.enable = true;
                    settings.passkeys.enable = false;
                };
            }
        ]).programs.spectra.vault;
    withVault = evalWith {vault.enable = true;};
    vaultNoAuto = evalWith {
        vault = {
            enable = true;
            autostart = false;
        };
    };
    vaultRange =
        builtins.tryEval
        (evalWith {
            vault = {
                enable = true;
                settings.clipboard.clear_s = 9999;
            };
        }).xdg.configFile."spectra/vault.toml".source.drvPath;

    # Autofill: off by default (no session variables, no wrappers); on, with a
    # browser whose .desktop names its program by path and an app with a bare Exec.
    fakeBrowser = pkgs.runCommand "fakebrowser" {meta.mainProgram = "fakebrowser";} ''
        mkdir -p $out/bin $out/share/applications $out/share/icons
        printf '#!/bin/sh\n' > $out/bin/fakebrowser; chmod +x $out/bin/fakebrowser
        printf '#!/bin/sh\n' > $out/bin/helper; chmod +x $out/bin/helper
        printf '[Desktop Entry]\nName=B\nExec=%s/bin/fakebrowser %%U\nIcon=b\n' $out > $out/share/applications/b.desktop
    '';
    fakeElectron = pkgs.runCommand "fakeelectron" {meta.mainProgram = "fakeelectron";} ''
        mkdir -p $out/bin $out/share/applications
        printf '#!/bin/sh\n' > $out/bin/fakeelectron; chmod +x $out/bin/fakeelectron
        printf '[Desktop Entry]\nName=E\nExec=fakeelectron %%U\n' > $out/share/applications/e.desktop
    '';
    autofillWith = af:
        hm [
            {
                programs.spectra.vault = {
                    enable = true;
                    autofill = af;
                };
            }
        ];
    quteBridge = on:
        (hm [
            {
                programs.qutebrowser.enable = true;
                programs.spectra.vault = {
                    enable = true;
                    autofill = {
                        enable = true;
                        qt = true;
                        qutebrowser = on;
                    };
                };
            }
        ]).programs.qutebrowser.extraConfig;
    afOff = autofillWith {packages = [fakeBrowser];};
    afOn = autofillWith {
        enable = true;
        trigger = "key";
        packages = [fakeBrowser fakeElectron];
    };
    afWrapped = afOn.programs.spectra.vault.autofill.wrapped;
    afWrapFn = afOn.programs.spectra.vault.autofill.wrap;
    afWrapOff = afOff.programs.spectra.vault.autofill.wrap fakeBrowser;
    # The real thing evaluates: a Chromium browser and an Electron app.
    afReal =
        (autofillWith {
            enable = true;
            packages = [pkgs.chromium pkgs.vesktop];
        }).programs.spectra.vault.autofill.wrapped;
in
    assert lib.assertMsg (vaultPkgs == ["spectra-vault"]) "vault alone installs spectra-vault only: ${toString vaultPkgs}";
    assert lib.assertMsg ((vals vaultOnly.programs.spectra.vault).clipboard.clear_s == 20) "vault.toml lacks clear_s";
    assert lib.assertMsg (withVault.programs.spectra.shell.package.passthru.spectra-vault != null) "vault.enable puts spectra-vault into the shell";
    assert lib.assertMsg (cfg.programs.spectra.shell.package.passthru.spectra-vault == null) "the shell alone has no vault";
    assert lib.assertMsg (builtins.attrNames vaultOnly.systemd.user.services == ["spectra-vault"] && lib.hasSuffix "/bin/spectra-vault serve" vaultOnly.systemd.user.services.spectra-vault.Service.ExecStart) "vault alone adds only its own unit";
    # The vault starts with the session; autostart = false: on use only.
    assert lib.assertMsg (let
        v = vaultOnly.systemd.user.services.spectra-vault;
    in
        v.Install.WantedBy == ["graphical-session.target"] && v.Unit.After == ["graphical-session.target"] && v.Unit.PartOf == ["graphical-session.target"] && v.Service.Restart == "on-failure") "vault unit is wanted by graphical-session.target";
    assert lib.assertMsg (!(vaultNoAuto.systemd.user.services.spectra-vault ? Install) && lib.elem "SPECTRA_VAULT_AUTOSTART=0" vaultNoAuto.systemd.user.services.spectra.Service.Environment) "vault.autostart = false: no [Install], the daemon told";
    assert lib.assertMsg (!(lib.any (lib.hasPrefix "SPECTRA_VAULT_AUTOSTART") withVault.systemd.user.services.spectra.Service.Environment)) "autostart on: the daemon starts the vault";
    assert lib.assertMsg (passkeysOn.passkeys.enable && !passkeysMine.passkeys.enable && !((vals vaultOnly.programs.spectra.vault) ? passkeys)) "vault.passkeys.enable: [passkeys] enable in vault.toml";
    assert lib.assertMsg (!vaultRange.success) "vault clipboard.clear_s = 9999 is out of range (0-600)";
    assert lib.assertMsg (!(withVault.xdg.configFile ? "spectra/vault.toml")) "no vault.toml without vault settings";
    assert lib.assertMsg (!(afOff.home.sessionVariables ? GNOME_ACCESSIBILITY) && !(afOff.systemd.user.sessionVariables ? GNOME_ACCESSIBILITY) && !(afOff.xdg.configFile ? "spectra/vault.toml") && lib.all (p: !(lib.hasSuffix "-spectra-a11y" (p.name or ""))) afOff.home.packages) "autofill off: no accessibility variables, no wrappers, nothing in vault.toml";
    assert lib.assertMsg (afOn.home.sessionVariables.GNOME_ACCESSIBILITY == "1" && !(afOn.home.sessionVariables ? QT_LINUX_ACCESSIBILITY_ALWAYS_ON) && afOn.systemd.user.sessionVariables.GNOME_ACCESSIBILITY == "1" && !(afOn.systemd.user.sessionVariables ? QT_LINUX_ACCESSIBILITY_ALWAYS_ON)) "autofill on: GNOME_ACCESSIBILITY only (Qt is its own option)";
    assert lib.assertMsg ((autofillWith {
            enable = true;
            qt = true;
        }).home.sessionVariables.QT_LINUX_ACCESSIBILITY_ALWAYS_ON
        == "1") "autofill.qt: the Qt variable";
    assert lib.assertMsg ((vals afOn.programs.spectra.vault).autofill.enable && (vals afOn.programs.spectra.vault).autofill.trigger == "key") "autofill on: vault.toml";
    assert lib.assertMsg (lib.length afWrapped == 2 && lib.all (p: lib.elem p afOn.home.packages) [fakeBrowser fakeElectron]) "autofill: the apps and their wrappers";
    assert lib.assertMsg (lib.hasSuffix "-spectra-a11y" (afWrapFn fakeElectron).name && afWrapOff == fakeBrowser) "autofill.wrap: wraps while on, identity while off";
    assert lib.assertMsg (lib.all (p: lib.hasSuffix "-spectra-a11y.drv" p.drvPath) afReal) "autofill: chromium and vesktop wrappers evaluate";
    assert lib.assertMsg (lib.hasPrefix "config.source(\"/nix/store/" (quteBridge true) && lib.hasSuffix "qutebrowser.py\")" (quteBridge true) && quteBridge false == "") "autofill.qutebrowser: the vault's hook at the end of config.py, only when on"; ''
        b=${lib.elemAt afWrapped 0}; e=${lib.elemAt afWrapped 1}
        grep -q -- --force-renderer-accessibility $b/bin/fakebrowser
        grep -qx "Exec=$b/bin/fakebrowser %U" $b/share/applications/b.desktop
        grep -qx "Icon=b" $b/share/applications/b.desktop
        [ ! -e $b/bin/helper ]
        grep -q -- --force-renderer-accessibility $e/bin/fakeelectron
        grep -qx "Exec=fakeelectron %U" $e/share/applications/e.desktop
    ''
