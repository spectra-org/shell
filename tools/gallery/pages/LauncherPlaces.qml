import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/modules/launcher"

// Where the launcher opens: bottom, top, centre, out of the bar, with
// the bar on the left. Fewer rows than eight: the
// screens are small, the rows give way.
Page {
    Component.onCompleted: Launcher.query = "f"
    Component.onDestruction: Launcher.query = ""

    Grid {
        columns: 2
        spacing: Look.space.xl

        LauncherScreen {
            label: "LP1 bottom"
            position: "bottom"
        }
        LauncherScreen {
            label: "LP2 top"
            position: "top"
        }
        LauncherScreen {
            label: "LP3 center"
            position: "center"
            results: FakeLauncher.launcherResults.slice(0, 3)
        }
        LauncherScreen {
            label: "LP4 bar"
            position: "bar"
        }
    }
}
