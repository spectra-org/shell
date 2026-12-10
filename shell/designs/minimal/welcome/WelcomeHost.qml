import Quickshell
import QtQuick
import "../../../modules/welcome"

// The welcome (173, WL1): its facts and, on the monitor it opened on,
// either the full-screen stepper or, while a step's own window is out
// (`appOpen`), only the waiting pill. The stepper's layer is unmapped
// meanwhile and made anew when the welcome comes back, so it maps on the
// Overlay layer above whatever is there, a fullscreen window too.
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
                }
            }
            LazyLoader {
                active: screenScope.here && Welcome.appOpen
                WelcomeWait {
                    screen: screenScope.modelData
                }
            }
        }
    }
}
