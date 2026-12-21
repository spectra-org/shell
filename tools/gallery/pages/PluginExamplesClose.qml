import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/plugins"
import "../shell/modules/plugins"

// The example plugins (the plugins repo: git-repos, world-clock,
// vpn-switch) in the bar of the hero desk, close up (the docs site's
// Plugins page): each with its popout open, and world-clock's widget. The
// state is what the real daemon made of them (PluginExamples, from
// $GALLERY_PLUGINS: the command module and the process plugin ran, the
// VPN's first connection picked); world-clock is loaded from its folder
// and asks `date` here. 16:9, grabbed 1280 px wide (SceneCase crop).
Page {
    id: page

    readonly property var galleryState: PluginExamples.ready ? {
        plugins: PluginExamples.state
    } : ({})

    Component.onCompleted: Plugins.localRun = PluginExamples.run
    Component.onDestruction: Plugins.localRun = null

    readonly property var bar: ({
            entries: ["workspaces", "custom:git-repos", "plugin:world-clock", "plugin:vpn-switch", "spacer", "clock", "audio", "modes"]
        })
    // The top of the desk: the workspaces, then the examples.
    readonly property var crop: ({
            x: 0,
            y: 150,
            w: 640,
            h: 360
        })

    Column {
        spacing: Look.space.xl

        Text {
            visible: !PluginExamples.ready
            text: "no example plugins: set GALLERY_PLUGINS (tools/gallery/plugin-examples.sh)"
            color: Theme.error
        }

        Grid {
            columns: 2
            spacing: Look.space.xl

            SceneCase {
                label: "git-repos"
                crop: page.crop

                SceneDesk {
                    id: d1
                    bar: page.bar
                    overlay: BarPopoutBody {
                        x: d1.barReserve
                        width: d1.width - d1.barReserve
                        height: d1.height
                        shown: PluginExamples.ready
                        anchorY: 300
                        content: Component {
                            CustomMenu {
                                name: "git-repos"
                            }
                        }
                    }
                }
            }
            SceneCase {
                label: "world-clock"
                crop: page.crop

                SceneDesk {
                    id: d2
                    bar: page.bar
                    overlay: BarPopoutBody {
                        x: d2.barReserve
                        width: d2.width - d2.barReserve
                        height: d2.height
                        shown: PluginExamples.ready
                        anchorY: 380
                        content: Component {
                            PluginPopout {
                                name: "world-clock"
                                monitor: "DP-1"
                            }
                        }
                    }
                }
            }
            SceneCase {
                label: "world-clock-widget"
                crop: ({
                        x: 1280,
                        y: 0,
                        w: 640,
                        h: 360
                    })

                SceneDesk {
                    id: d3
                    bar: page.bar
                    dock: false
                    // [plugins.world-clock.widget] position = "top-right"
                    overlay: PluginCard {
                        visible: PluginExamples.ready
                        x: d3.areaX + d3.areaW - width - Look.space.lg
                        y: d3.areaY + Look.space.lg
                        width: PluginExamples.state?.qml?.["world-clock"]?.widget?.size ?? 320
                        name: "world-clock"
                        monitor: "DP-1"
                    }
                }
            }
            SceneCase {
                label: "vpn-switch"
                crop: page.crop

                SceneDesk {
                    id: d4
                    bar: page.bar
                    overlay: BarPopoutBody {
                        x: d4.barReserve
                        width: d4.width - d4.barReserve
                        height: d4.height
                        shown: PluginExamples.ready
                        anchorY: 375
                        content: Component {
                            CustomMenu {
                                name: "vpn-switch"
                            }
                        }
                    }
                }
            }
        }
    }
}
