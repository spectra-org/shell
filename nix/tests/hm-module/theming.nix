# Theming: the targets, the lines in other apps' configs, the loaders, light/dark, the revert.
t: let
    inherit (t) lib pkgs nc hm;
    # Every built-in, with kitty and tmux under Home Manager.
    themingWith = extra:
        hm [
            {
                programs.kitty.enable = true;
                programs.tmux.enable = true;
                programs.qutebrowser.enable = true;
                programs.fish.enable = true;
                programs.neovim.enable = true;
                programs.yazi.enable = true;
                programs.bat.enable = true;
                programs.delta.enable = true;
                programs.fzf.enable = true;
                programs.lsd.enable = true;
                programs.atuin = {
                    enable = true;
                    settings.theme.name = "stylix";
                };
                programs.starship = {
                    enable = true;
                    settings.palette = "catppuccin_macchiato";
                };
                programs.spectra =
                    {
                        shell.enable = true;
                        advanced.checkConfig = false;
                        hyprland.enable = true;
                    }
                    // extra;
            }
        ];
    theming = set: themingWith {theming = {enable = true;} // set;};
    themingOn = theming {apps = ["kitty" "btop" "tmux" "hyprland" "vesktop" "fish" "nvim" "starship" "zen"];};
    themingOff = themingWith {};
    # The Zen loader goes into the unwrapped package; nothing while off.
    zenStub = pkgs.runCommand "zen-stub" {} "mkdir -p $out";
    zenOn = themingOn.programs.spectra.theming.zen.withLoader zenStub;
    zenOff = themingOff.programs.spectra.theming.zen.withLoader zenStub;
    themingWeb = styles:
        theming {
            apps = ["zen-web"];
            settings.web.styles = styles;
        };
    themingWebSet = (themingWeb ["proton"]).programs.spectra.theming.settings.web;
    zenWebOn = (themingWeb ["proton"]).programs.spectra.theming.zen.withLoader zenStub;
    # Signal, Element and Teams get the Electron loader, Prism the live-themes patch; nothing while off.
    themingApps = theming {apps = ["signal" "element" "teams" "prism" "qutebrowser" "icons"];};
    electronStub = pkgs.runCommand "signal-stub" {} "mkdir -p $out";
    signalOn = themingApps.programs.spectra.theming.signal.withLoader electronStub;
    signalOff = themingOff.programs.spectra.theming.signal.withLoader electronStub;
    teamsOn = themingApps.programs.spectra.theming.teams.withLoader electronStub;
    teamsOff = themingOff.programs.spectra.theming.teams.withLoader electronStub;
    prismOn = themingApps.programs.spectra.theming.prism.withLoader pkgs.prismlauncher;
    prismOff = themingOff.programs.spectra.theming.prism.withLoader pkgs.prismlauncher;
    wrapOf = th: th.programs.spectra.theming.wrap;
    themingObsidian = theming {
        apps = ["obsidian"];
        obsidian.vaults = ["Obsidian/main"];
    };
    themingObsidianRuntime = theming {apps = ["obsidian"];};
    themingHyprLine = theming {
        apps = ["hyprland"];
        hyprland.inConfig = true;
    };
    themingOnlyFish = theming {
        apps = ["fish"];
        terminalApps = [];
    };
    # dconf (132): the packaged dconf, Stylix's icon variants; the activatable portal.
    themingDconf = hm [
        {
            stylix.icons = {
                enable = true;
                light = "Papirus-Light";
                dark = "Papirus-Dark";
            };
            # Stylix's gnome target with polarity "either", and its qt target's Kvantum theme.
            dconf.settings."org/gnome/desktop/interface".color-scheme = "default";
            qt.kvantum.settings.General.theme = "Base16Kvantum";
            programs.spectra = {
                shell.enable = true;
                advanced.checkConfig = false;
                theming = {
                    enable = true;
                    apps = ["dconf" "gtk" "kvantum"];
                    portal.activation = true;
                };
            };
        }
    ];
    dconfSet = themingDconf.programs.spectra.theming.settings;
    dconfStep = themingDconf.home.activation.spectraThemingDconf or {};
    portalService = themingDconf.xdg.dataFile."dbus-1/services/org.freedesktop.impl.portal.desktop.spectra.service".text or "";
    # From the settings, not the file: the file names the fallback renders, which would build spectra-theming here.
    themingSet = themingOn.programs.spectra.theming.settings;
    themingState = "/home/u/.local/state/spectra/theming";
    # GTK: the @import goes to Stylix's gtk target when it runs, else to Home Manager's gtk.
    themingGtk = stylixOn:
        hm [
            {
                options.stylix.targets.gtk = {
                    enable = lib.mkOption {default = stylixOn;};
                    extraCss = lib.mkOption {
                        type = lib.types.lines;
                        default = "";
                    };
                };
                options.gtk = lib.genAttrs ["gtk3" "gtk4"] (_: {
                    extraCss = lib.mkOption {
                        type = lib.types.lines;
                        default = "";
                    };
                });
            }
            {
                programs.spectra = {
                    shell.enable = true;
                    advanced.checkConfig = false;
                    theming = {
                        enable = true;
                        apps = ["gtk"];
                    };
                };
            }
        ];
    gtkImport = ''@import url("file://${themingState}/gtk.css");'';
in
    assert lib.assertMsg (themingOn.xdg.configFile ? "spectra/theming.toml" && lib.sort lib.lessThan (builtins.attrNames themingSet.targets) == ["btop" "fish" "hyprland" "kitty" "nvim" "starship" "tmux" "vesktop" "zen"] && lib.hasPrefix "/nix/store/" (nc themingSet.fallback) && lib.hasSuffix "-spectra-theming-fallback" (nc themingSet.fallback)) "theming.toml: targets and the Stylix fallback";
    assert lib.assertMsg (themingOn.systemd.user.services.spectra-theming.Install.WantedBy == ["graphical-session.target"] && lib.hasSuffix "/bin/spectra-theming serve" themingOn.systemd.user.services.spectra-theming.Service.ExecStart) "theming: its unit starts with the session";
    assert lib.assertMsg (themingOn.programs.btop.settings.color_theme == "${themingState}/btop.theme") "theming: btop points at its file";
    assert lib.assertMsg (lib.hasInfix "include ${themingState}/kitty.conf" themingOn.programs.kitty.extraConfig && lib.hasInfix "source-file -q ${themingState}/tmux.conf" themingOn.programs.tmux.extraConfig) "theming: kitty and tmux includes";
    assert lib.assertMsg (!(lib.hasInfix "theming" themingOn.xdg.configFile."spectra/hyprland.lua".text) && lib.hasInfix ''pcall(dofile, "${themingState}/hyprland.lua")'' themingHyprLine.xdg.configFile."spectra/hyprland.lua".text) "theming: Hyprland at runtime; the line only with hyprland.inConfig";
    assert lib.assertMsg (themingOn.programs.spectra.theming.hyprland.includeLine == ''pcall(dofile, "${themingState}/hyprland.lua")'' && themingOff.programs.spectra.theming.files.kitty.includeLine == "include ${themingState}/kitty.conf" && themingOff.programs.spectra.theming.files.tmux.path == "${themingState}/tmux.conf" && themingOff.programs.spectra.theming.files.zen.includeLine == null) "theming: the read-only paths and lines, also with theming off";
    assert lib.assertMsg (themingObsidianRuntime.warnings == [] && themingObsidianRuntime.home.file == {}) "theming: obsidian without vaults in Nix (obsidian add at runtime)";
    assert lib.assertMsg (!(themingOn.xdg.configFile ? "vesktop/themes") && !(themingOn.home.activation ? spectraThemingVesktop)) "theming: no Vesktop folder link (the service copies the theme in)";
    assert lib.assertMsg (!(themingOn.home.activation ? spectraThemingRevert)) "theming on: no revert step";
    assert lib.assertMsg (zenOn.drvPath != zenStub.drvPath && lib.hasInfix "spectra-theming.cfg" zenOn.postInstall && lib.hasInfix "defaults/pref/spectra-theming.js" zenOn.postInstall && zenOff.drvPath == zenStub.drvPath) "theming: the Zen loader only while zen is on";
    assert lib.assertMsg ((wrapOf themingApps "signal" electronStub).drvPath == signalOn.drvPath && (wrapOf themingOff "signal" electronStub).drvPath == electronStub.drvPath && (wrapOf themingApps "prism" pkgs.prismlauncher).drvPath == prismOn.drvPath && (wrapOf themingApps "zen" zenStub).drvPath == zenStub.drvPath && (wrapOf themingOn "zen" zenStub).drvPath == zenOn.drvPath) "theming: wrap applies the target's loader while it is on, else the package unchanged";
    assert lib.assertMsg ((wrapOf themingApps "qutebrowser" electronStub).drvPath == electronStub.drvPath && (wrapOf themingApps "nonesuch" electronStub).drvPath == electronStub.drvPath) "theming: wrap leaves a target without a loader and an unknown name unchanged";
    assert lib.assertMsg (signalOn.drvPath != electronStub.drvPath && lib.hasSuffix "-spectra-theming" signalOn.name && signalOff.drvPath == electronStub.drvPath && teamsOn.drvPath != electronStub.drvPath && teamsOff.drvPath == electronStub.drvPath && prismOn.drvPath != pkgs.prismlauncher.drvPath && prismOff.drvPath == pkgs.prismlauncher.drvPath && themingApps.programs.spectra.theming.settings.targets ? prism) "theming: the Electron loader and Prism's patch only while their target is on";
    assert lib.assertMsg (lib.hasPrefix "config.source(\"/nix/store/" themingApps.programs.qutebrowser.extraConfig && lib.hasInfix "qutebrowser.py\")" themingApps.programs.qutebrowser.extraConfig && themingApps.programs.spectra.theming.settings.targets ? qutebrowser && themingOn.programs.qutebrowser.extraConfig == "" && themingOff.programs.qutebrowser.extraConfig == "") "theming: the qutebrowser hook only with its target on";
    assert lib.assertMsg (themingApps.xdg.systemDirs.data == ["${themingState}/share"] && themingApps.programs.spectra.theming.settings.targets ? icons && themingOn.xdg.systemDirs.data == [] && themingOff.xdg.systemDirs.data == []) "theming: the themed icons first in XDG_DATA_DIRS, only with icons on";
    assert lib.assertMsg (lib.hasInfix "XDG_DATA_DIRS=${themingState}/share$${XDG_DATA_DIRS:+:$$XDG_DATA_DIRS} exec" themingApps.systemd.user.services.spectra.Service.ExecStart && lib.hasInfix "/bin/spectra shell --qs" themingApps.systemd.user.services.spectra.Service.ExecStart && !(lib.hasInfix "XDG_DATA_DIRS" themingOn.systemd.user.services.spectra.Service.ExecStart)) "theming: the shell unit prepends the themed icon dir at start, only with icons on";
    assert lib.assertMsg (lib.hasSuffix "-source" (nc themingWebSet.userstyles) && lib.hasSuffix "/bin/lessc" (nc themingWebSet.lessc) && themingWebSet.styles == ["proton"] && (themingWeb ["proton"]).warnings == [] && (themingWeb []).warnings != [] && zenWebOn.drvPath != zenStub.drvPath) "theming: zen-web gets the pinned userstyles, lessc and the loader";
    assert lib.assertMsg (lib.hasInfix "function __spectra_theming --on-event fish_prompt" themingOn.programs.fish.interactiveShellInit && lib.hasInfix "/spectra/theming\"" themingOn.programs.neovim.initLua) "theming: the fish hook and the nvim loader";
    assert lib.assertMsg (!themingOn.stylix.targets.fish.enable && themingOff.stylix.targets.fish.enable) "theming: Stylix's fish escape codes off only while theming runs";
    # Terminal apps: on the terminal's palette, Stylix's hex targets off; your own atuin theme name overridden.
    assert lib.assertMsg (!themingOn.stylix.targets.yazi.enable && !themingOn.stylix.targets.bat.enable && !themingOn.stylix.targets.fzf.enable) "theming: Stylix's yazi, bat, fzf targets off";
    assert lib.assertMsg (lib.hasSuffix "/assets/themes/base16-256.tmTheme" themingOn.programs.yazi.theme.mgr.syntect_theme && themingOn.programs.bat.config.theme == "base16-256" && themingOn.programs.delta.options.syntax-theme == "base16-256" && themingOn.programs.fzf.defaultOptions == ["--color=16"]) "theming: yazi, bat, delta, fzf on the palette";
    assert lib.assertMsg (themingOn.programs.atuin.settings.theme.name == "spectra" && toString themingOn.xdg.configFile."atuin/themes/spectra.toml".source == ((import ../../sources.nix).theming + "/palette/atuin.toml") && toString themingOn.programs.lsd.colors == ((import ../../sources.nix).theming + "/palette/lsd-colors.yaml")) "theming: atuin and lsd palette themes";
    assert lib.assertMsg (themingOnlyFish.programs.bat.config == {} && themingOnlyFish.stylix.targets.yazi.enable) "theming: terminalApps = [] leaves them alone";
    assert lib.assertMsg (lib.hasSuffix "-spectra-theming-starship.toml" (nc themingSet.targets.starship.template) && themingOn.programs.starship.settings.palette == "catppuccin_macchiato") "theming: starship's template from its settings, its own file untouched";
    assert lib.assertMsg (themingObsidian.programs.spectra.theming.settings.obsidian.vaults == ["Obsidian/main"] && themingObsidian.home.file == {} && themingObsidian.warnings == [] && (themingSet.obsidian.vaults or null) == null && themingOff.home.file == {}) "theming: the Obsidian vaults go to the service, only with obsidian on; no links";
    assert lib.assertMsg ((themingGtk true).stylix.targets.gtk.extraCss == gtkImport && (themingGtk true).gtk.gtk4.extraCss == "") "theming: the gtk import after Stylix's colours";
    assert lib.assertMsg ((themingGtk false).gtk.gtk3.extraCss == gtkImport && (themingGtk false).gtk.gtk4.extraCss == gtkImport && (themingGtk false).stylix.targets.gtk.extraCss == "") "theming: the gtk import without Stylix's gtk target";
    assert lib.assertMsg (builtins.attrNames (themingGtk true).programs.spectra.theming.settings.targets == ["gtk"]) "theming: the gtk target";
    assert lib.assertMsg (lib.hasSuffix "/bin/dconf" (nc dconfSet.dconf.command) && dconfSet.icons.variants.light == "Papirus-Light" && dconfSet.icons.variants.dark == "Papirus-Dark" && dconfSet.targets ? dconf && (themingSet.dconf.command or null) == null) "theming: dconf gets the packaged dconf and Stylix's icon variants, only with its target";
    assert lib.assertMsg (lib.hasInfix "/bin/spectra-theming portal" portalService && lib.hasInfix "SystemdService=spectra-theming-portal.service" portalService && themingDconf.systemd.user.services.spectra-theming-portal.Service.Type == "dbus" && !(themingOn.xdg.dataFile ? "dbus-1/services/org.freedesktop.impl.portal.desktop.spectra.service") && !(themingOff.systemd.user.services ? spectra-theming-portal)) "theming: the activatable portal only with portal.activation and gtk";
    assert lib.assertMsg (dconfStep.after or [] == ["dconfSettings"] && lib.hasInfix "/bin/spectra-theming after-switch '/org/gnome/desktop/interface/color-scheme=" dconfStep.data && lib.hasInfix "default" dconfStep.data && !(lib.hasInfix "icon-theme" dconfStep.data) && lib.hasInfix "|| true" dconfStep.data && !(themingOn.home.activation ? spectraThemingDconf) && !(themingOff.home.activation ? spectraThemingDconf)) "theming: dconf: after Home Manager's dconf step, theming's color-scheme back over Stylix's (only with the dconf target and a declared key)";
    assert lib.assertMsg (themingDconf.qt.kvantum.settings.General.theme == "Spectra" && themingDconf.qt.kvantum.enable && dconfSet.targets ? kvantum && themingOn.qt.kvantum.settings == {}) "theming: kvantum: the Spectra theme named over Stylix's Base16Kvantum, only with its target";
    # Off while Spectra stays: nothing of it in any config, and the revert step runs.
    assert lib.assertMsg (themingOff.home.activation ? spectraThemingRevert && lib.hasInfix "spectra-theming revert" themingOff.home.activation.spectraThemingRevert.data) "theming off: the activation reverts";
    assert lib.assertMsg (themingOff.stylix.targets.yazi.enable && themingOff.stylix.targets.bat.enable && themingOff.stylix.targets.fzf.enable && themingOff.programs.yazi.theme == {} && themingOff.programs.bat.config == {} && themingOff.programs.delta.options == {} && themingOff.programs.fzf.defaultOptions == [] && themingOff.programs.atuin.settings.theme.name == "stylix" && themingOff.programs.lsd.colors == {} && !(themingOff.xdg.configFile ? "atuin/themes/spectra.toml")) "theming off: the terminal apps back on Stylix and your own theme";
    assert lib.assertMsg (!(themingOff.programs.btop.settings ? color_theme) && themingOff.programs.kitty.extraConfig == "" && themingOff.programs.tmux.extraConfig == "" && themingOff.programs.fish.interactiveShellInit == "" && themingOff.programs.neovim.initLua == "" && !(themingOff.xdg.configFile ? "vesktop/themes") && !(themingOff.xdg.configFile ? "spectra/theming.toml") && !(themingOff.systemd.user.services ? spectra-theming) && !(lib.hasInfix "theming" themingOff.xdg.configFile."spectra/hyprland.lua".text)) "theming off: no include, pointer, link or unit"; ""
