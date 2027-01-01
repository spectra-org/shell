import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/modules/launcher"

// The launcher's looks: tint and filled (bottom drawer, the
// field at the bottom), no results, and the field on top (top drawer).
// Typed "f"; favourites have a heart.
Page {
    Component.onCompleted: Launcher.query = "f"
    Component.onDestruction: Launcher.query = ""

    Grid {
        columns: 2
        spacing: Look.space.xl

        LauncherScreen {
            label: "LS1 tint (default), bottom"
            bar: false
        }
        LauncherScreen {
            label: "LS2 filled, bottom"
            look: "filled"
            bar: false
            results: FakeLauncher.launcherResults.slice(0, 4)
        }
        LauncherScreen {
            label: "no results"
            bar: false
            results: []
        }
        LauncherScreen {
            label: "filled, top: the field on top"
            position: "top"
            look: "filled"
            bar: false
            results: FakeLauncher.launcherResults.slice(0, 5)
        }
    }
}
