import Quickshell
import QtQuick
import "../../../modules/welcome"

// The welcome (173, WL1): its facts, and the stepper on the monitor it
// opened on. While an app's own window is open over it (`appOpen`), the
// stepper is made again on the Bottom layer without its scrim, so the app
// window is on top.
Scope {
    WelcomeFacts {}

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData
            readonly property bool here: Welcome.open && (Welcome.screenName === modelData.name || (Welcome.screenName === "" && modelData === Quickshell.screens[0]))

            LazyLoader {
                active: screenScope.here && !Welcome.appOpen
                WelcomeWindow {
                    screen: screenScope.modelData
                    behind: false
                }
            }
            LazyLoader {
                active: screenScope.here && Welcome.appOpen
                WelcomeWindow {
                    screen: screenScope.modelData
                    behind: true
                }
            }
        }
    }
}
