import Quickshell
import QtQuick
import "../../../modules/welcome"

// The welcome (173, WL1): its facts, the stepper's window (Hyprland puts
// it on the focused monitor) and, while a step's own window is out
// (`appOpen`), the waiting pill on the monitor it opened on.
Scope {
    WelcomeFacts {}

    LazyLoader {
        active: Welcome.open
        WelcomeWindow {}
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData
            readonly property bool here: Welcome.screenName === modelData.name || (Welcome.screenName === "" && modelData === Quickshell.screens[0])

            LazyLoader {
                active: Welcome.open && Welcome.appOpen && screenScope.here
                WelcomeWait {
                    screen: screenScope.modelData
                }
            }
        }
    }
}
