import QtQuick
import Quickshell
import "../shell/core"
import "../shell/designs/minimal"

// The wallpaper picker (the launcher's wallpaper mode) open on the hero
// desk (the docs site, 147): the strip with the monitor chips, for one
// monitor and for all. Pictures: icons/wallpapers (as LauncherModes).
Page {
    id: page

    readonly property string pics: Quickshell.shellDir + "/icons/wallpapers/"
    readonly property var pictures: ["mountain-sketches.jpg", "dunes at dusk.png", "harbour.png", "violet haze.png", "nebula.png", "moss.png", "desk.png"].map((rel, i) => ({
                path: pics + "w" + (i + 1) + ".png",
                rel: rel
            }))
    property var saved: null
    property bool ready: false

    // The monitors' pictures, set before the scenes are made.
    Component.onCompleted: {
        saved = Daemon.state;
        const s = Object.assign({}, Daemon.state);
        s.wallpaper = {
            "DP-1": {
                path: pics + "w4.png",
                fit: "cover"
            },
            "DP-2": {
                path: pics + "w1.png",
                fit: "cover"
            }
        };
        Daemon.state = s;
        ready = true;
    }
    Component.onDestruction: Daemon.state = saved

    Loader {
        active: page.ready
        sourceComponent: Grid {
            columns: 2
            spacing: Look.space.xl

            Repeater {
                model: [["this monitor", "DP-1"], ["every monitor", ""]]

                SceneCase {
                    id: c
                    required property var modelData
                    label: modelData[0]

                    SceneLauncher {
                        dock: false
                        query: ""
                        mode: "wallpapers"
                        results: page.pictures
                        targets: ["", "DP-1", "DP-2"]
                        target: c.modelData[1]
                    }
                }
            }
        }
    }
}
