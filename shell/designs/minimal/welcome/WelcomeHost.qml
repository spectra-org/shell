import Quickshell
import QtQuick
import "../../../modules/welcome"

// The welcome (173, WV1): its facts and, on the monitor it opened on, the
// full-screen stepper or, while a step's own window or another polkit
// agent's prompt is out, only the waiting pill. The stepper is made on the
// first open there and kept: closed or stepped aside its layer is unmapped
// (not destroyed), so it comes back as it was, mapped anew on the Overlay
// layer above whatever is there, a fullscreen window too.
Scope {
    WelcomeFacts {}

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData
            readonly property bool here: Welcome.open && (Welcome.screenName === modelData.name || (Welcome.screenName === "" && modelData === Quickshell.screens[0]))
            readonly property bool aside: Welcome.appOpen || Welcome.promptOut
            property bool used: false
            onHereChanged: if (here)
                used = true

            LazyLoader {
                active: screenScope.used
                WelcomeWindow {
                    screen: screenScope.modelData
                    wanted: screenScope.here && !screenScope.aside
                }
            }
            LazyLoader {
                active: screenScope.here && screenScope.aside
                WelcomeWait {
                    screen: screenScope.modelData
                }
            }
        }
    }
}
