# Gaming: the wrapped packages and MangoHud.conf.
t: let
    inherit (t) lib pkgs cfg hm;
    # A stand-in spectra and a game with three kinds of Exec (into the
    # package, bare, another absolute path) and DBusActivatable.
    fakeSpectra = pkgs.runCommand "spectra" {} "mkdir -p $out/bin; printf '#!/bin/sh\\n' > $out/bin/spectra-mangohud; chmod +x $out/bin/spectra-mangohud";
    game = pkgs.runCommand "game" {} ''
        mkdir -p $out/bin $out/share/applications
        printf '#!/bin/sh\n' > $out/bin/game; chmod +x $out/bin/game
        printf '[Desktop Entry]\nName=Game\nExec=%s/bin/game %%U\nDBusActivatable=true\nCategories=Game\n' $out > $out/share/applications/game.desktop
        printf '[Desktop Entry]\nName=Bare\nExec=game --x\n' > $out/share/applications/bare.desktop
        printf '[Desktop Entry]\nName=Other\nExec=/opt/other/run\n' > $out/share/applications/other.desktop
    '';
    gamingWith = gaming:
        hm [
            {
                programs.spectra = {
                    shell = {
                        enable = true;
                        package = fakeSpectra;
                    };
                    inherit gaming;
                };
            }
        ];
    gaming = gamingWith {
        packages = [game];
        vulkanPackages = [game];
    };
    gamingPkgs = gaming.home.packages;
    wrappers = lib.filter (p: lib.hasSuffix "-spectra-mangohud" (p.name or "")) gamingPkgs;
    mangoConf = gaming.xdg.configFile."spectra/MangoHud.conf".text;
in
    assert lib.assertMsg (lib.length wrappers == 2) "expected two wrapped game packages, got ${toString (map (p: p.name) gamingPkgs)}";
    assert lib.assertMsg (lib.all (p: (p.meta.priority or 5) < 5) wrappers) "wrapped packages must win (hiPrio)";
    assert lib.assertMsg (lib.length (lib.filter (p: p == game) gamingPkgs) == 2) "the wrapped package itself is installed too";
    assert lib.assertMsg (lib.hasInfix "output_folder=/home/u/.local/state/spectra/mangohud\n" mangoConf && lib.hasInfix "autostart_log=1" mangoConf) "MangoHud.conf: ${mangoConf}";
    assert lib.assertMsg (cfg.xdg.configFile ? "spectra/MangoHud.conf") "MangoHud.conf is written by default"; ''
        smh=${fakeSpectra}/bin/spectra-mangohud
        vk=0
        for w in ${lib.concatMapStringsSep " " toString wrappers}; do
          if grep -q -- --vulkan $w/bin/game; then flag=--vulkan; vk=$((vk + 1)); else flag=; fi
          grep -q -- "$smh" $w/bin/game
          grep -q -- "${game}/bin/game" $w/bin/game
          grep -qx "Exec=$w/bin/game %U" $w/share/applications/game.desktop
          ! grep -q DBusActivatable $w/share/applications/game.desktop || exit 1
          grep -qx "Categories=Game" $w/share/applications/game.desktop
          grep -qx "Exec=game --x" $w/share/applications/bare.desktop
          grep -qx "Exec=$smh $flag /opt/other/run" $w/share/applications/other.desktop
          echo "$w ok ($flag)"
        done
        [ "$vk" = 1 ]
    ''
