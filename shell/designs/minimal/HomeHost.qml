import Quickshell
import QtQuick
import "../../modules/dock"
import "../../modules/home"

// Spectra's side of the home app (088): the room's desktop widget and the
// overview; nothing is created while home is unused.
Scope {
    // Home (088): the room's desktop widget, only while the home service
    // shows a room with `[home.widget] enable` (nothing is created when home
    // is unused). Docked, the dock column shows it instead.
    Variants {
        model: Quickshell.screens

        Scope {
            id: homeScope
            required property var modelData

            LazyLoader {
                active: Home.ok && (Home.widget.enable ?? false)
                HomeWidget {
                    screen: homeScope.modelData
                    available: Home.widgetOn(homeScope.modelData.name) && !Dock.holds("home", homeScope.modelData.name)
                }
            }
        }
    }

    // Home overview: where `[overview] place` puts it, on the
    // screen spectra:home (or the home popout's grid button) opened it on:
    // the big panel (default), the right-edge drawer, or one app window.
    // Nothing is created unless the home service shows a room.
    Variants {
        model: Quickshell.screens

        Scope {
            id: homeOverviewScope
            required property var modelData
            readonly property bool here: Home.overviewOpen && Home.overviewScreen === modelData.name

            LazyLoader {
                active: Home.available && Home.overviewPlace === "panel"
                HomePanel {
                    screen: homeOverviewScope.modelData
                    active: homeOverviewScope.here
                }
            }
            LazyLoader {
                active: Home.available && Home.overviewPlace === "drawer"
                HomeDrawer {
                    screen: homeOverviewScope.modelData
                    active: homeOverviewScope.here
                }
            }
        }
    }
    LazyLoader {
        active: Home.available && Home.overviewPlace === "window"
        HomeWindow {}
    }
}
