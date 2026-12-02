import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../../modules/sharing"
import ".."

// The share tab's window ([sharing.indicator] look = "tab"), joined to the top edge near the right
// corner of its screen. Reserves nothing and takes no input (empty mask);
// the window under it keeps its clicks.
PanelWindow {
    id: win

    readonly property bool sharesThis: Sharing.monitors.indexOf(win.screen?.name ?? "") >= 0
    readonly property string label: {
        if (win.sharesThis)
            return "Sharing this screen";
        if (Sharing.monitors.length > 0)
            return "Sharing " + Sharing.monitors.join(", ");
        return Sharing.window ? "Sharing a window" : "Sharing";
    }

    anchors {
        top: true
        right: true
    }
    margins.right: Look.space.xxl
    implicitWidth: content.implicitWidth
    implicitHeight: content.implicitHeight
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "spectra-sharing"
    color: "transparent"
    mask: Region {}

    SharingTabContent {
        id: content
        anchors.fill: parent
        label: win.label
    }
}
