# The shared .desktop rewrite as theming's Electron loader uses it: every path into the package moved, DBusActivatable gone.
t: let
    wd = t.pkgs.callPackage ((import ../../sources.nix).kit + "/nix/modules/lib/wrap-desktop.nix") {};
in ''
    (
      ${wd.desktopScript}
      d=$(mktemp -d)
      printf '[Desktop Entry]\nExec=/old/pkg/bin/app %%U\nTryExec=/old/pkg/bin/app\nIcon=/old/pkg/share/icon.png\nDBusActivatable=true\nExec=/opt/other\n' > $d/in.desktop
      spectraDesktop $d/in.desktop $d/out.desktop "" /old/pkg /new/out
      grep -qx "Exec=/new/out/bin/app %U" $d/out.desktop
      grep -qx "TryExec=/new/out/bin/app" $d/out.desktop
      grep -qx "Icon=/new/out/share/icon.png" $d/out.desktop
      grep -qx "Exec=/opt/other" $d/out.desktop
      ! grep -q DBusActivatable $d/out.desktop || exit 1
    )
''
