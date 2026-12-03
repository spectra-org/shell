import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/music"

// Where the music library opens (`place`), one whole desktop per value
// (the docs site, 147), as the shell's hosts draw it: float (MusicFloat:
// centred over a scrim), drawer (MusicDrawer: out of the right edge),
// dock (MusicDock: a full-height panel on the right edge), widget
// (MusicWidget: a card at the top right). "window" is SceneMusicLayouts'
// window cell. Every app at the default layout (the service's, from the
// fake config: no saved layout).
Page {
    id: page

    readonly property var music: ({
            layout: ["float", "drawer", "dock", "widget"].reduce((m, p) => Object.assign(m, {
                    [p]: {}
                }), {})
        })

    component Desk: SceneDesk {
        dock: false
        music: page.music
    }

    Grid {
        columns: 2
        spacing: Look.space.xl

        SceneCase {
            label: "float"

            Desk {
                id: floatDesk
                overlay: Item {
                    anchors.fill: parent

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.scrim
                        opacity: MusicLook.scrim
                    }
                    Surface {
                        id: box
                        width: Math.round(Math.min(MusicLook.floatSize.w, floatDesk.width * MusicLook.floatShare))
                        height: Math.round(Math.min(MusicLook.floatSize.h, floatDesk.height * MusicLook.floatShare))
                        anchors.centerIn: parent
                        radius: Look.radiusLarge
                        level: "normal"
                        floating: true

                        MusicApp {
                            place: "float"
                            anchors.fill: parent
                            backdrop: box.color
                        }
                    }
                }
            }
        }

        SceneCase {
            label: "drawer"

            Desk {
                id: drawerDesk
                overlay: EdgeDrawer {
                    id: drawer
                    edge: "right"
                    shown: true
                    boxWidth: MusicLook.drawer.w
                    boxHeight: Math.min(MusicLook.drawer.h, drawerDesk.height - 2 * fillet - 2 * Look.space.xl)
                    width: implicitWidth
                    height: implicitHeight
                    x: drawerDesk.width - width
                    y: (drawerDesk.height - height) / 2

                    MusicApp {
                        place: "drawer"
                        width: drawer.boxWidth
                        height: drawer.boxHeight
                        backdrop: Look.surfaceColor(Look.barLevel)
                    }
                }
            }
        }

        SceneCase {
            label: "dock"

            Desk {
                id: dockDesk
                overlay: SideDrawer {
                    edge: "right"
                    shown: true
                    fullWidth: MusicLook.dockWidth
                    level: Look.barLevel
                    width: implicitWidth
                    height: dockDesk.height
                    x: dockDesk.width - width

                    MusicApp {
                        place: "dock"
                        anchors.fill: parent
                        backdrop: Look.surfaceColor(Look.barLevel)
                    }
                }
            }
        }

        SceneCase {
            label: "widget"

            Desk {
                id: widgetDesk
                Surface {
                    id: card
                    width: MusicLook.widget.w
                    height: Math.min(MusicLook.widget.h, widgetDesk.height - 2 * Look.widgetEdge)
                    x: widgetDesk.width - width - Look.widgetEdge
                    y: Look.widgetEdge
                    radius: Look.radiusLarge
                    level: "normal"
                    floating: true

                    MusicApp {
                        place: "widget"
                        anchors.fill: parent
                        backdrop: card.color
                    }
                }
            }
        }
    }
}
