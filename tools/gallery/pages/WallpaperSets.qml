import Quickshell
import QtQuick
import "../shell/core"
import "../shell/modules/wallpaper"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/wallpaper"

// Wallpaper sets (128): the Sets tab (WSET1) of the wallpaper picker (the
// launcher's wallpaper mode) on a three-monitor
// desk (left 2560, main 3440, right 2560), the set applied last changed by
// hand on the right, and the save sheet (WSAVE2). Album covers stand in for
// pictures.
Page {
    id: page

    property var savedState
    property var savedWallpapers

    readonly property string covers: Quickshell.shellDir + "/icons/covers/"
    readonly property var screens: [
        {
            name: "DP-2",
            width: 2560,
            height: 1440
        },
        {
            name: "DP-1",
            width: 3440,
            height: 1440
        },
        {
            name: "DP-3",
            width: 2560,
            height: 1440
        }
    ]

    function set(name, l, m, r, seed, config) {
        return {
            name: name,
            config: config === true,
            seed: seed,
            private: false,
            pictures: [],
            placed: {
                "DP-2": covers + l,
                "DP-1": covers + m,
                "DP-3": covers + r
            }
        };
    }
    readonly property var sets: [set("Fog", "c6.png", "c7.png", "c8.png", null, false), set("Forest", "c4.png", "c5.png", "c6.png", "main", true), set("Golden hour", "c2.png", "c3.png", "c4.png", "all", false), set("Mountains", "c1.png", "c2.png", "c3.png", "main", false), set("Night city", "c5.png", "c8.png", "c1.png", "right-of-main", false)]

    Component.onCompleted: {
        savedState = Daemon.state;
        savedWallpapers = Wallpaper.list;
        Daemon.state = Object.assign({}, Daemon.state ?? {}, {
            roles: {
                main: "DP-1",
                left_of_main: "DP-2",
                right_of_main: "DP-3"
            },
            wallpaper: {
                "DP-2": {
                    path: covers + "c1.png",
                    fit: "cover"
                },
                "DP-1": {
                    path: covers + "c2.png",
                    fit: "cover"
                },
                "DP-3": {
                    path: covers + "c8.png",
                    fit: "cover"
                }
            }
        });
        Wallpaper.list = Object.assign({}, Wallpaper.listDefault, {
            sets: sets,
            set: {
                name: "Mountains",
                changed: ["DP-3"]
            }
        });
    }
    Component.onDestruction: {
        Daemon.state = savedState;
        Wallpaper.list = savedWallpapers;
    }

    Column {
        spacing: Look.space.xl

        WallpaperBox {
            width: 1280
            wallTab: "sets"
            sets: page.sets
            screens: page.screens
        }

        // The box grows to hold the sheet.
        WallpaperBox {
            width: 1280
            wallTab: "sets"
            saving: true
            sets: page.sets
            screens: page.screens
        }

        // The sheet alone: a saved set's name typed (it replaces that
        // one), colours from all three.
        SaveSetSheet {
            width: Look.launcherWidth
            screens: page.screens
            seedIndex: 4
            name: "Mountains"
        }
    }
}
