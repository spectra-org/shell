# Eval-only check of theming's Stylix side: stylixTargetsOff, Element's
# use_system_theme, the fallback's mode and the palette target.
{pkgs}: let
    inherit (pkgs) lib;
    stubs = import ../stubs.nix {inherit lib;};
    stylixMap = import ((import ../sources.nix).theming + "/nix/stylix-map.nix");
    mapped = lib.unique (lib.concatLists (lib.attrValues stylixMap.targets));
    stubbed = lib.attrNames stubs.hm.options.stylix.targets;
    # A Stylix stand-in: every mapped target, on unless something says otherwise.
    stylixStub = {
        options.stylix.targets = lib.genAttrs (lib.subtractLists stubbed mapped) (_: {
            enable = lib.mkOption {
                type = lib.types.bool;
                default = true;
            };
        });
        options.programs.element-desktop.settings = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = {};
        };
    };
    evalWith = theming: extra:
        (lib.evalModules {
            modules = [
                stubs.hm
                ../modules/home
                stylixStub
                extra
                {
                    _module.args.pkgs = pkgs;
                    programs.spectra = {
                        shell.enable = true;
                        advanced.checkConfig = false;
                        inherit theming;
                    };
                }
            ];
        }).config;
    apps = ["kitty" "btop" "zen" "nvim" "vesktop" "element" "gtk" "palette"];
    on = off: {
        enable = true;
        inherit apps;
        stylixTargetsOff = off;
    };
    all = evalWith (on ["all"]) {};
    one = evalWith (on ["btop"]) {};
    none = evalWith (on []) {};
    stopped = evalWith {stylixTargetsOff = ["all"];} {};
    yours = evalWith (on ["all"]) {stylix.targets.kitty.enable = true;};
    enabled = c: lib.filter (t: c.stylix.targets.${t}.enable) mapped;
    useSystem = c: c.programs.element-desktop.settings.setting_defaults.use_system_theme or null;
in
    # The table itself: a change here is a change of what users get switched off.
    assert lib.assertMsg (lib.attrNames stylixMap.targets == ["btop" "fish" "hyprland" "kitty" "nvim" "obsidian" "qutebrowser" "starship" "tmux" "vesktop" "zen"]) "stylix map: the apps";
    assert lib.assertMsg (mapped == ["btop" "fish" "hyprland" "kitty" "neovim" "nixvim" "nvf" "vim" "obsidian" "qutebrowser" "starship" "tmux" "vesktop" "nixcord" "zen-browser"]) "stylix map: the targets";
    assert lib.assertMsg (enabled all == ["hyprland" "obsidian" "qutebrowser" "starship" "tmux"]) "all: every target of an app in apps off, the rest on (${toString (enabled all)})";
    assert lib.assertMsg (!one.stylix.targets.btop.enable && one.stylix.targets.kitty.enable && one.stylix.targets.zen-browser.enable) "a list: only its apps";
    assert lib.assertMsg (enabled none == lib.filter (t: t != "fish") mapped) "default []: only the fish target off (theming's own rule)";
    assert lib.assertMsg (enabled stopped == mapped) "theming off: nothing off";
    assert lib.assertMsg (yours.stylix.targets.kitty.enable && !yours.stylix.targets.btop.enable) "your own setting wins";
    assert lib.assertMsg (useSystem all == true && useSystem stopped == null && useSystem (evalWith (on []) {programs.element-desktop.settings.setting_defaults.use_system_theme = false;}) == false) "element: use_system_theme by default while element is on";
    assert lib.assertMsg (all.programs.spectra.theming.settings.targets ? palette && lib.hasSuffix "/spectra/theming/palette.yaml" all.programs.spectra.theming.files.palette.path) "palette: a target, its path in files";
    assert lib.assertMsg (stylixMap.mode "either" == "dark" && stylixMap.mode "light" == "light" && stylixMap.mode "dark" == "dark") "fallback mode: either is dark";
        pkgs.runCommand "theming-stylix" {} "touch $out"
