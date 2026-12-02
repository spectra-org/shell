import Quickshell
import QtQuick
import Quickshell.Wayland
import "../../modules/music"
import "music"

// The music library docked (`[music] place = "dock"`): a full-height
// panel MusicLook.dockWidth wide joined to the left or right screen edge
// (`position`; top and bottom: right), sliding out of it (SideDrawer).
// While open it reserves its width (from the start of the slide in until
// the slide out has finished), so windows make room.
// The window stays mapped (empty input region while closed). It takes the
// keyboard on demand (a click into it): typing elsewhere keeps working
// while it is open. Esc closes.
//   active: the library is open on this screen
PanelWindow {
    id: panel

    property bool active: false

    readonly property string edge: Music.edge === "left" ? "left" : "right"
    readonly property bool up: active || drawer.progress > 0

    anchors {
        top: true
        bottom: true
        left: panel.edge === "left"
        right: panel.edge === "right"
    }
    implicitWidth: drawer.implicitWidth
    property int zone: 0
    exclusiveZone: zone
    onActiveChanged: {
        if (active)
            zone = MusicLook.dockWidth;
    }
    Connections {
        target: drawer
        function onProgressChanged() {
            if (!panel.active && drawer.progress <= 0)
                panel.zone = 0;
        }
    }
    Component.onCompleted: zone = active ? MusicLook.dockWidth : 0

    WlrLayershell.namespace: "spectra-music"
    WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    color: "transparent"
    visible: true
    mask: Region {
        item: panel.up ? drawer.box : null
    }

    SideDrawer {
        id: drawer
        anchors.fill: parent
        edge: panel.edge
        shown: panel.active
        fullWidth: MusicLook.dockWidth
        level: Look.barLevel

        MusicApp {
            place: "dock"
            anchors.fill: parent
            backdrop: Look.surfaceColor(Look.barLevel)
            shown: panel.active
            focus: true
            dpr: panel.screen?.devicePixelRatio ?? 1
            onCloseRequested: Music.closePanel()
        }
    }
}
