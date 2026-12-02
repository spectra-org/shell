import Quickshell
import Quickshell.Wayland
import QtQuick
import "game"

// Gaming stats: the panel on the stats monitor's right edge,
// sliding out of it in SideDrawer (GameOverlayContent inside). The window is
// mapped while game mode wants the panel or the slide is not finished; its
// input region is the panel.
// It reserves its width (exclusiveZone) from the start of the slide in until
// the slide out has finished, so windows make room while it moves.
//   wanted: game mode wants the panel on this screen
PanelWindow {
    id: panel

    property bool wanted: false

    readonly property bool up: wanted || drawer.progress > 0

    anchors {
        top: true
        bottom: true
        right: true
    }
    implicitWidth: drawer.implicitWidth
    property int zone: 0
    exclusiveZone: zone
    onWantedChanged: {
        if (wanted)
            zone = Look.statsWidth;
    }
    Connections {
        target: drawer
        function onProgressChanged() {
            if (!panel.wanted && drawer.progress <= 0)
                panel.zone = 0;
        }
    }
    Component.onCompleted: zone = wanted ? Look.statsWidth : 0

    WlrLayershell.namespace: "spectra-stats"
    color: "transparent"
    // Mapped from the slide in's start to the slide out's end only (148);
    // a `no_anim` layer rule keeps Hyprland's fade off the slide.
    visible: up
    mask: Region {
        item: panel.up ? drawer.box : null
    }

    SideDrawer {
        id: drawer
        anchors.fill: parent
        shown: panel.wanted
        fullWidth: Look.statsWidth

        GameOverlayContent {
            anchors.fill: parent
            color: "transparent"
        }
    }
}
