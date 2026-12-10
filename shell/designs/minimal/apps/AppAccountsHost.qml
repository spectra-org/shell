import Quickshell
import QtQuick
import "../../../core"
import "../../../modules/music"
import "../../../modules/calendar"
import "../../../modules/home"

// Spectra's side of the apps without an account: their facts and Add
// account (AppAccountsFacts), and the Connect widgets where an app's widget
// would be (`[apps.<app>] no_account = "connect"`).
Scope {
    AppAccountsFacts {}

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData
            readonly property string name: modelData.name

            LazyLoader {
                active: AppAccounts.connects("music")
                AppConnectWidget {
                    app: "music"
                    screen: screenScope.modelData
                    homeSpot: ["top-left", "top-right", "bottom-left", "bottom-right", "center"].includes(Music.spot) ? Music.spot : Music.spot === "left" ? "top-left" : "top-right"
                    // The open library (its accounts page) takes the card's place.
                    available: AppAccounts.connects("music") && Music.widgetOn(screenScope.name) && Music.openOn !== screenScope.name
                }
            }
            LazyLoader {
                active: AppAccounts.connects("calendar")
                AppConnectWidget {
                    app: "calendar"
                    screen: screenScope.modelData
                    homeSpot: Calendar.widgetConf.position ?? "top-left"
                    available: AppAccounts.connects("calendar") && Calendar.widgetOn(screenScope.name)
                }
            }
            LazyLoader {
                active: AppAccounts.connects("home")
                AppConnectWidget {
                    app: "home"
                    screen: screenScope.modelData
                    homeSpot: Home.widget.position ?? "bottom-left"
                    available: AppAccounts.connects("home") && (Home.widget.enable ?? false) && Home.monitors.includes(screenScope.name)
                }
            }
        }
    }
}
