import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/platform"
import "../shell/designs/minimal/plugins"
import "../shell/modules/plugins"

// QML plugins (184 tier 2) through the real loader: the sample
// (docs/examples/plugins/ws-windows, PW1) in the bar, its popout and its
// widget card, over fake Hyprland windows (workspace 2 on DP-1: three
// windows, the browser focused); a broken plugin (a missing module) keeps
// its placeholder glyph. Settings › Plugins shows both (Settings page).
Page {
    id: page

    readonly property var galleryState: ({
            plugins: FakePlugins.info("connected")
        })

    // Input data: Hyprland's workspaces and windows (classes and glyphs only).
    Component.onCompleted: PluginData.fake = {
        workspaces: [
            {
                id: 1,
                name: "1",
                monitor: "DP-1",
                active: false,
                focused: false,
                special: false
            },
            {
                id: 2,
                name: "2",
                monitor: "DP-1",
                active: true,
                focused: true,
                special: false
            }
        ],
        windows: [
            {
                id: "0x1",
                class: "firefox",
                icon: "language",
                workspace: 2,
                focused: true,
                floating: false,
                fullscreen: false
            },
            {
                id: "0x2",
                class: "kitty",
                icon: "terminal",
                workspace: 2,
                focused: false,
                floating: false,
                fullscreen: false
            },
            {
                id: "0x3",
                class: "code",
                icon: "code",
                workspace: 2,
                focused: false,
                floating: false,
                fullscreen: false
            },
            {
                id: "0x4",
                class: "spotify",
                icon: "music_note",
                workspace: 1,
                focused: false,
                floating: false,
                fullscreen: false
            }
        ]
    }
    Component.onDestruction: PluginData.fake = null

    component Frame: Rectangle {
        height: 360
        radius: Look.radiusSmall
        color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
        clip: true
    }

    Column {
        spacing: Look.space.sm

        Label {
            role: "caption"
            text: "ws-windows · bar · popout · widget; broken"
        }
        Row {
            spacing: Look.space.lg
            Component.onCompleted: Cells.add("plugins-qml", this)

            Frame {
                width: Look.barWidth + 2 * Look.barMargin

                Surface {
                    x: Look.barMargin
                    y: Look.barMargin
                    width: Look.barWidth
                    height: parent.height - 2 * Look.barMargin
                    level: Look.barLevel
                    radius: Look.barFloating ? Look.radiusFull : 0

                    Column {
                        y: 80
                        width: parent.width
                        spacing: Look.barGap

                        PluginEntry {
                            width: parent.width
                            name: "ws-windows"
                            monitor: "DP-1"
                        }
                        PluginEntry {
                            width: parent.width
                            name: "broken"
                            monitor: "DP-1"
                        }
                        ViewSlot {
                            view: "clock"
                            slot: "bar"
                            width: parent.width
                            cfg: ({
                                    format: "hh\nmm"
                                })
                        }
                    }
                }
            }
            Frame {
                width: Look.barPopoutMaxWidth + Look.space.lg

                BarPopoutBody {
                    anchors.fill: parent
                    shown: true
                    anchorY: 120
                    content: Component {
                        PluginPopout {
                            name: "ws-windows"
                            monitor: "DP-1"
                        }
                    }
                }
            }
            Frame {
                width: 320 + 2 * Look.space.lg

                PluginCard {
                    x: Look.space.lg
                    y: Look.space.lg
                    width: 320
                    name: "ws-windows"
                    monitor: "DP-1"
                }
            }
        }
    }
}
