import QtQuick
import Quickshell.Wayland
import "../../../core"
import ".."

// The desktop widget of an app with no account and `[apps.<app>]
// no_account = "connect"`: the small AppConnectCard where the app's widget
// would be (its own placement group, `<app>-connect`). Docked widgets
// float it at their corner.
//   app: "music" | "calendar" | "home"
DesktopWidget {
    id: widget

    required property string app

    group: app + "-connect"
    cardWidth: card.width
    follow: "covered"
    card: card
    WlrLayershell.namespace: "spectra-" + app + "-connect"

    AppConnectCard {
        id: card
        app: widget.app
    }
}
