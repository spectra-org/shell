//@ pragma UseQApplication
// QApplication: tray right-click menus (platform menus) need it.
// Icons from the GTK icon theme: qt5ct gives Quickshell no icon theme. Apps
// the shell starts get the original value back (core/SessionEnv).
//@ pragma Env QT_QPA_PLATFORMTHEME=gtk3
// App windows get the app id (Hyprland class) "spectra", not "org.quickshell";
// Quickshell sets one per process.
//@ pragma AppId spectra
// The shell is the desktop: never the desktop's colours (kit DesktopColours).
//@ pragma Env SPECTRA_THEME_SOURCE=spectra
import Quickshell
import QtQuick
import "core"
// The brightness keys: every design has them.
import "modules/brightness"
// Imported so Quickshell scans it: QML nodes import it as Spectra.Contracts
// (qs.contracts), sharing the shell's types and Router.
import "contracts" as Contracts

ShellRoot {
    // The router link (196): hosts the QML nodes, serves the contract objects.
    Component.onCompleted: {
        Router.start();
        // Referencing the singleton registers its shortcuts.
        LightKeys.light;
    }

    // LazyLoader, not Loader: only a Reloadable passes a reload on to the
    // design, so reloadable objects (the session lock above all) take over
    // their old instances and singletons get their PersistentProperties back.
    LazyLoader {
        active: true
        source: "designs/" + (Quickshell.env("SPECTRA_DESIGN") || "minimal") + "/Design.qml"
    }
}
