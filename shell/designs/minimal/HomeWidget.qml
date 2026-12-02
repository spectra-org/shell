import QtQuick
import Quickshell.Wayland
import "../../modules/home"
import "home"

// The room's desktop widget (`[home.widget]` place "float"), one window per
// screen (DesktopWidget): the home package's card. Moves to a free spot when
// covered. Docked ("dock") it is a section of the dock column instead
// (WidgetDockBody).
DesktopWidget {
    id: widget

    readonly property var conf: Home.widget

    group: "home"
    homeSpot: conf.position ?? "bottom-left"
    cardWidth: conf.size ?? 360
    follow: conf.follow ?? "covered"
    candidates: (conf.follow_monitors ?? []).length > 0 ? Home.followTargets : []
    card: box
    WlrLayershell.namespace: "spectra-home-widget"

    HomeWidgetContent {
        id: box
        width: widget.cardWidth
        popup: true
    }
}
