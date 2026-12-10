import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../../core"
import "../../../modules/layouts"
import ".."

// The dock pill's window: top centre of the main monitor, over windows,
// reserving nothing and taking no input. Mapped only while the pill shows
// or slides away (148).
PanelWindow {
    id: win

    readonly property string mainName: Daemon.state?.roles?.main ?? ""
    screen: Quickshell.screens.find(s => s.name === win.mainName) ?? null

    anchors.top: true
    implicitWidth: pill.implicitWidth + 2 * Look.space.lg
    implicitHeight: pill.implicitHeight + Look.space.lg
    visible: win.screen !== null && (Layouts.showing || pill.progress > 0)
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-toast"
    color: "transparent"
    mask: Region {}

    LayoutPill {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        shown: Layouts.showing
        name: Layouts.restored
    }
}
