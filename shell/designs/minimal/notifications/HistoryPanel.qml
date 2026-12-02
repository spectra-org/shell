import Quickshell
import Quickshell.Hyprland
import QtQuick
import ".."
import Quickshell.Wayland
import "../../../modules/notifications"

// Notification history, toggled by spectra:history, one window per screen
// (`wanted` on the panel's screen). Overlay: reserves no space; takes the
// keyboard only while wanted.
// place "drawer" (default): HistoryPanelContent in a SideDrawer joined to the
// right screen edge, sliding out of it. A click outside closes it. The window
// is mapped from the slide in's start to the slide out's end (148); a
// `no_anim` layer rule keeps Hyprland's fade off the slide.
// place "float": a floating card off the edge; the window maps only while
// wanted.
//   wanted: the panel is open on this screen
PanelWindow {
    id: panel

    property bool wanted: false

    readonly property bool _drawer: Notifications.place !== "float"
    readonly property bool _up: wanted || drawer.progress > 0

    anchors {
        top: true
        right: true
        bottom: true
    }
    implicitWidth: _drawer ? drawer.implicitWidth : Look.historyWidth
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-notifications"
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"
    visible: _drawer ? _up : wanted
    mask: Region {
        item: panel._drawer ? (panel._up ? drawer.box : null) : content
    }

    // A click outside closes it: a Hyprland focus grab, taken a moment
    // after opening so the opening key or click does not clear it.
    property bool grabLive: false
    onWantedChanged: {
        if (wanted)
            grabDelay.restart();
        else {
            grabDelay.stop();
            grabLive = false;
        }
    }
    Timer {
        id: grabDelay
        interval: 80
        onTriggered: panel.grabLive = panel.wanted
    }
    HyprlandFocusGrab {
        active: panel.grabLive && panel.visible
        windows: [panel]
        onCleared: Notifications.close()
    }

    SideDrawer {
        id: drawer
        anchors.fill: parent
        visible: panel._drawer
        shown: panel.wanted && panel._drawer
        fullWidth: Look.historyWidth
    }

    // One content item: it moves into the drawer's slot or fills the window.
    HistoryPanelContent {
        id: content
        parent: panel._drawer ? drawer.slot : panel.contentItem
        anchors.fill: parent
        framed: !panel._drawer
        shown: panel.wanted
    }
}
