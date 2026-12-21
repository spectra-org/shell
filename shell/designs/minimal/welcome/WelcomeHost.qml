import Quickshell
import QtQuick
import "../../../modules/welcome"

// The welcome (173, WV1): its facts, its app window (WelcomeWindow) and,
// while a step's own window or another polkit agent's prompt is out, the
// waiting pill on the monitor it opened on instead. The window is made on
// the first open and kept: hidden it keeps its card, so it comes back as it
// was, a new toplevel that the compositor focuses.
Scope {
    id: host

    readonly property bool aside: Welcome.appOpen || Welcome.promptOut
    property bool used: false

    Connections {
        target: Welcome
        function onOpenChanged(): void {
            if (Welcome.open)
                host.used = true;
        }
    }

    Component.onCompleted: if (Welcome.open)
        used = true

    WelcomeFacts {}

    LazyLoader {
        active: host.used
        WelcomeWindow {
            wanted: Welcome.open && !host.aside
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData
            readonly property bool here: Welcome.open && (Welcome.screenName === modelData.name || (Welcome.screenName === "" && modelData === Quickshell.screens[0]))

            LazyLoader {
                active: screenScope.here && host.aside
                WelcomeWait {
                    screen: screenScope.modelData
                }
            }
        }
    }
}
