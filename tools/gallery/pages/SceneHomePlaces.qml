import QtQuick
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/home"

// Where the home overview opens (`[overview] place`), one whole desktop per
// value (the docs site, 147): an app window (as SceneHome), the panel
// centred on the screen (HomePanel, no scrim by default), the drawer out
// of the right edge (HomeDrawer). The fake house (FakeHome).
Page {
    id: page

    readonly property var info: FakeHome.info(true)

    Grid {
        columns: 2
        spacing: Look.space.xl

        SceneCase {
            label: "window"

            SceneDesk {
                id: winDesk
                dock: false

                SceneWindow {
                    width: HomeLook.windowSize.w
                    height: HomeLook.windowSize.h
                    x: winDesk.areaX + (winDesk.areaW - width) / 2
                    y: winDesk.areaY + (winDesk.areaH - height) / 2
                    active: true
                    floating: true

                    HomeOverview {
                        anchors.fill: parent
                        place: "window"
                        info: page.info
                        room: ""
                    }
                }
            }
        }

        SceneCase {
            label: "panel"

            SceneDesk {
                id: panelDesk
                dock: false

                overlay: Surface {
                    width: Math.round(Math.min(HomeLook.overviewSize.w, panelDesk.width * HomeLook.overviewShare))
                    height: Math.round(Math.min(HomeLook.overviewSize.h, panelDesk.height * HomeLook.overviewShare))
                    x: (panelDesk.width - width) / 2
                    y: (panelDesk.height - height) / 2
                    radius: Look.radiusLarge
                    level: "normal"
                    floating: true

                    HomeOverview {
                        anchors.fill: parent
                        place: "panel"
                        info: page.info
                        room: ""
                    }
                }
            }
        }

        SceneCase {
            label: "drawer"

            SceneDesk {
                id: drawerDesk
                dock: false

                overlay: EdgeDrawer {
                    id: drawer
                    edge: "right"
                    shown: true
                    boxWidth: HomeLook.drawerWidth
                    boxHeight: Math.max(0, drawerDesk.height - 2 * fillet - 2 * Look.space.xl)
                    width: implicitWidth
                    height: implicitHeight
                    x: drawerDesk.width - width
                    y: (drawerDesk.height - height) / 2

                    HomeOverview {
                        width: drawer.boxWidth
                        height: drawer.boxHeight
                        place: "drawer"
                        info: page.info
                        room: ""
                    }
                }
            }
        }
    }
}
