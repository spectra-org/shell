import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/plugins"
import "../shell/modules/plugins"

// The example plugins (the plugins repo: git-repos, world-clock,
// vpn-switch) on the hero desk, close up like SceneTrayClose (the docs
// site's Plugins page): their entries before the clock, one popout open
// beside its entry per picture, and world-clock's widget at its place.
// The state is what the real daemon made of them (PluginExamples, from
// $GALLERY_PLUGINS: the command module and the process plugin ran, the
// VPN's first connection picked); world-clock is loaded from its folder,
// asks `date` here and reads the gallery's clock (Spectra.now). 16:9,
// grabbed 1280 px wide (SceneCase crop).
Page {
    id: page

    readonly property var galleryState: PluginExamples.ready ? {
        plugins: PluginExamples.state
    } : ({})

    Component.onCompleted: Plugins.localRun = PluginExamples.run
    Component.onDestruction: Plugins.localRun = null

    readonly property var bar: ({
            entries: ["workspaces", "spacer", "weather", "custom:git-repos", "plugin:world-clock", "plugin:vpn-switch", "clock", "audio", "modes"]
        })
    // The lower part of the bar down to its end, where the entries sit, with
    // the desktop beside it.
    readonly property var crop: ({
            x: 0,
            y: 664,
            w: 736,
            h: 414
        })

    // world-clock's widget at `position = "top-right"`: the work area's
    // corner, as PluginWidget places it.
    component WidgetCard: PluginCard {
        required property var desk
        visible: PluginExamples.ready
        x: desk.areaX + desk.areaW - width
        y: desk.areaY
        width: 320
        name: "world-clock"
        monitor: "DP-1"
    }

    component Popout: SceneCase {
        id: cell
        property int anchorY: 0
        property Component body

        SceneDesk {
            id: desk
            bar: page.bar
            overlay: BarPopoutBody {
                x: desk.barReserve
                width: desk.width - desk.barReserve
                height: desk.height
                shown: PluginExamples.ready
                anchorY: cell.anchorY
                content: cell.body
            }
        }
    }

    Column {
        spacing: Look.space.xl

        Text {
            visible: !PluginExamples.ready
            text: "no example plugins: set GALLERY_PLUGINS (tools/gallery/plugin-examples.sh)"
            color: Theme.error
        }

        // The page's first picture: the three in the bar, world-clock's
        // widget at its place.
        SceneCase {
            label: "desk"
            crop: ({
                    x: 0,
                    y: 0,
                    w: 1920,
                    h: 1080
                })

            SceneDesk {
                id: full
                bar: page.bar
                dock: false
                overlay: WidgetCard {
                    desk: full
                }
            }
        }

        Grid {
            columns: 2
            spacing: Look.space.xl

            Popout {
                label: "git-repos"
                crop: page.crop
                anchorY: 812
                body: Component {
                    CustomMenu {
                        name: "git-repos"
                    }
                }
            }
            Popout {
                label: "world-clock"
                crop: page.crop
                anchorY: 860
                body: Component {
                    PluginPopout {
                        name: "world-clock"
                        monitor: "DP-1"
                    }
                }
            }
            SceneCase {
                label: "world-clock-widget"
                // The top right of a desk without the widget dock.
                crop: ({
                        x: 1280,
                        y: 0,
                        w: 640,
                        h: 360
                    })

                SceneDesk {
                    id: wd
                    bar: page.bar
                    dock: false
                    overlay: WidgetCard {
                        desk: wd
                    }
                }
            }
            Popout {
                label: "vpn-switch"
                crop: page.crop
                anchorY: 900
                body: Component {
                    CustomMenu {
                        name: "vpn-switch"
                    }
                }
            }
        }
    }
}
