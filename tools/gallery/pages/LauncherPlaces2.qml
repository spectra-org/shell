import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/modules/launcher"

// Where the launcher opens, continued: corner (left and right
// bar), bar on a right bar, bottom without a bar.
Page {
    Component.onCompleted: Launcher.query = "f"
    Component.onDestruction: Launcher.query = ""

    Grid {
        columns: 2
        spacing: Look.space.xl

        LauncherScreen {
            label: "LP5 corner"
            position: "corner"
        }
        LauncherScreen {
            label: "corner, right bar, filled"
            position: "corner"
            look: "filled"
            atRight: true
            results: FakeLauncher.launcherResults.slice(0, 4)
        }
        LauncherScreen {
            label: "bar, right bar"
            position: "bar"
            atRight: true
            results: FakeLauncher.launcherResults.slice(0, 4)
        }
        LauncherScreen {
            label: "bottom, no bar, two results"
            position: "bottom"
            bar: false
            results: FakeLauncher.launcherResults.slice(0, 2)
        }
    }
}
