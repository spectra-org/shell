import QtQuick
import "../shell/core"
import "../shell/modules/wallpaper"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// Runtime choices (120). WP1: the wallpaper picker's footer chips and
// thumbnail badges: the sharing wallpaper (forest), a folder made private
// in the picker (city), one private by config (space, locked). MP2: a
// widget's "Show on" map over a media-sized card (a choice saved: DP-3)
// and a taller dock section (nothing saved: "Default" dimmed).
Page {
    id: page

    property var savedState: null
    property var savedWallpapers: null

    readonly property var screens: [
        {
            name: "DP-2",
            model: "CQ27G4",
            x: -2560,
            y: 0,
            width: 2560,
            height: 1440
        },
        {
            name: "DP-1",
            model: "U34G2G4R3",
            x: 0,
            y: 0,
            width: 3440,
            height: 1440
        },
        {
            name: "DP-3",
            model: "CQ27G4",
            x: 3440,
            y: 0,
            width: 2560,
            height: 1440
        }
    ]

    function marked(items) {
        return items.map(i => Object.assign({}, i, {
                private: i.rel.startsWith("city/") || i.rel.startsWith("space/")
            }));
    }
    function from(rel) {
        const all = marked(FakeDesk.wallpapers);
        const i = all.findIndex(x => x.rel === rel);
        return all.slice(i).concat(all.slice(0, i));
    }

    Component.onCompleted: {
        savedState = Daemon.state;
        savedWallpapers = Wallpaper.list;
        Daemon.state = Object.assign({}, Daemon.state ?? {}, {
            roles: {
                widgets: {
                    media: "DP-3"
                }
            }
        });
        Wallpaper.list = {
            dir: "/nonexistent",
            items: marked(FakeDesk.wallpapers),
            modes: {
                sharing: "/nonexistent/forest.jpg"
            },
            private: ["space", "city"],
            private_config: ["space"],
            choices: true
        };
    }
    Component.onDestruction: {
        Daemon.state = savedState;
        Wallpaper.list = savedWallpapers;
    }

    Column {
        spacing: Look.space.xl

        Repeater {
            model: ["nature/forest.jpg", "city/night.jpg", "space/nebula.png", "abstract/waves.png"]
            WallpaperBox {
                required property string modelData
                width: 1200
                results: page.from(modelData)
            }
        }

        Row {
            spacing: Look.space.xl

            Surface {
                width: 360
                height: 140
                radius: Look.radiusLarge
                WidgetMonitorPick {
                    anchors.fill: parent
                    group: "media"
                    screenName: "DP-2"
                    screens: page.screens
                    open: true
                }
            }
            Surface {
                width: 360
                height: 220
                radius: Look.radiusLarge
                WidgetMonitorPick {
                    anchors.fill: parent
                    group: "weather"
                    screenName: "DP-1"
                    screens: page.screens
                    open: true
                }
            }
        }
    }
}
