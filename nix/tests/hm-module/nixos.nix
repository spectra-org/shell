# The NixOS module: each piece sets only its own options; the app parts evaluate alone.
t: let
    inherit (t) lib nixosWith nixosOf appNixos;
    nxNone = nixosWith {};
    nxAll = nixosWith {
        users = ["me"];
        recording.enable = true;
        brightness.enable = true;
        vault.passkeys.enable = true;
    };
    nxLaptop = nixosWith {
        users = ["me"];
        laptop.enable = true;
    };
    nxLaptopTlp = nixosOf t.nixos [
        {
            programs.spectra.laptop.enable = true;
            services.tlp.enable = true;
        }
    ];
    nxLaptopNoPpd = nixosWith {
        laptop.enable = true;
        laptop.powerProfiles.enable = false;
    };
    backlightRule = t.nc ''SUBSYSTEM=="backlight", RUN+="${t.pkgs.coreutils}/bin/chgrp video /sys/class/backlight/%k/brightness", RUN+="${t.pkgs.coreutils}/bin/chmod g+w /sys/class/backlight/%k/brightness"'';
    nxAutofill = nixosWith {vault.autofill.enable = true;};
    portalWithYours = nixosOf t.nixos [
        {
            programs.spectra.theming.portal.enable = true;
            xdg.portal.config.hyprland.default = ["hyprland" "gtk"];
        }
    ];
    # The apps' system parts alone (nixosModules.spectra-vault, spectra-theming, spectra-files).
    vaultAlone = nixosOf (appNixos "vault") [
        {
            programs.spectra = {
                users = ["me"];
                vault.autofill.enable = true;
                vault.passkeys.enable = true;
            };
        }
    ];
    themingAlone = nixosOf (appNixos "theming") [{programs.spectra.theming.portal.enable = true;}];
    filesAlone = nixosOf (appNixos "files") [{programs.spectra.files.portal.enable = true;}];
in
    assert lib.assertMsg (!nxNone.services.gnome.at-spi2-core.enable && nxNone.environment.sessionVariables == {}) "nixos: no accessibility by default";
    assert lib.assertMsg (nxAutofill.environment.sessionVariables == {GNOME_ACCESSIBILITY = "1";} && nxAutofill.services.gnome.at-spi2-core.enable) "nixos autofill: at-spi2-core, GNOME_ACCESSIBILITY";
    assert lib.assertMsg (!nxNone.programs.gpu-screen-recorder.enable && !nxNone.hardware.i2c.enable && nxNone.boot.kernelModules == []) "nixos: nothing by default";
    assert lib.assertMsg (nxAll.programs.gpu-screen-recorder.enable && nxAll.hardware.i2c.enable && nxAll.users.groups.i2c.members == ["me"] && nxAll.users.users == {} && nxAll.services.spectra-vault-fido.enable && nxAll.users.groups.spectra-fido.members == ["me"] && nxAll.boot.kernelModules == ["uhid"] && nxAll.systemd.services ? spectra-vault-fido) "nixos: recording, brightness, passkeys";
    assert lib.assertMsg (!nxNone.services.upower.enable && !nxNone.services.power-profiles-daemon.enable && nxNone.services.udev.extraRules == "" && !(nxNone.users.groups ? video) && nxNone.services.logind.settings == {}) "nixos: no laptop pieces by default";
    assert lib.assertMsg (nxLaptop.services.upower.enable && nxLaptop.services.power-profiles-daemon.enable && nxLaptop.users.groups.video.members == ["me"] && lib.hasInfix backlightRule (t.nc nxLaptop.services.udev.extraRules) && lib.hasInfix ''KERNEL=="*kbd_backlight*"'' nxLaptop.services.udev.extraRules && nxLaptop.services.logind.settings.Login.HandleLidSwitchDocked == "ignore") "nixos laptop: upower, ppd, the backlight rule, the video group";
    assert lib.assertMsg (nxLaptopTlp.services.upower.enable && !nxLaptopTlp.services.power-profiles-daemon.enable) "nixos laptop: no ppd beside TLP";
    assert lib.assertMsg (nxLaptopNoPpd.services.upower.enable && !nxLaptopNoPpd.services.power-profiles-daemon.enable) "nixos laptop: each piece its own option";
    assert lib.assertMsg (!nxNone.services.spectra-vault-fido.enable && !(nxNone.systemd.services ? spectra-vault-fido)) "nixos: no passkey helper by default";
    assert lib.assertMsg (portalWithYours.xdg.portal.config.hyprland."org.freedesktop.impl.portal.Settings" == ["spectra" "gtk"] && portalWithYours.xdg.portal.config.hyprland.default == ["hyprland" "gtk"] && lib.length portalWithYours.xdg.portal.extraPortals == 1) "nixos: spectra first for Settings, your backends after";
    assert lib.assertMsg (nxNone.xdg.portal.extraPortals == [] && nxNone.xdg.portal.config == {}) "nixos: no portal by default";
    assert lib.assertMsg (vaultAlone.services.gnome.at-spi2-core.enable && vaultAlone.systemd.services ? spectra-vault-fido && vaultAlone.users.groups.spectra-fido.members == ["me"] && !(vaultAlone.programs.spectra ? recording)) "nixos: the vault's part alone";
    assert lib.assertMsg (lib.length themingAlone.xdg.portal.extraPortals == 1 && !(themingAlone.programs.spectra ? vault)) "nixos: theming's part alone";
    assert lib.assertMsg (filesAlone.xdg.portal.config.hyprland."org.freedesktop.impl.portal.FileChooser" == ["spectra-files" "gtk"] && !(filesAlone.programs.spectra ? vault)) "nixos: files' portal part alone"; ""
