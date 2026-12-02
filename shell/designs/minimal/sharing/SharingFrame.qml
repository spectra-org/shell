import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import "../../../modules/sharing"
import ".."

// Share frame ([sharing.indicator] frame): a thin error-red line round what is
// shared on this screen: the usable area for a whole monitor or the workspace on
// top, dashed for a region (Hyprland doesn't say where it is), round a shared
// window while its workspace is on top (following it). The window covers the
// whole screen (Sharing.framesOn gives screen coordinates), reserves nothing and
// takes no input (empty mask). Mapped only while it draws something.
PanelWindow {
    id: win

    // The screen as given: reading `screen` here looped, as mapping the window
    // (visible) touches it.
    property var target: null
    readonly property var frames: Sharing.framesOn(win.target, Look.sharingFrameGap, Look.sharingFrame)

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    visible: frames.length > 0
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "spectra-sharing-frame"
    color: "transparent"
    mask: Region {}

    // Hyprland sends no event while a window is dragged or resized and animates its
    // moves, and its geometry is only seen by polling (100 ms). Following that would
    // jump behind the window, so a window's frame fades out the moment its geometry
    // changes (or a move/float/fullscreen/workspace event comes) and back in, at the
    // new place, once it has rested for `rest` ms.
    readonly property int rest: 250
    property bool moving: false
    property string lastWindows: ""
    readonly property string windows: JSON.stringify(frames.filter(f => f.radius !== undefined && f.radius !== null).map(f => [f.x, f.y, f.w, f.h]))
    onWindowsChanged: {
        if (lastWindows !== "" && windows !== lastWindows)
            win.moved();
        lastWindows = windows;
    }
    function moved(): void {
        win.moving = true;
        settle.restart();
    }
    Timer {
        id: settle
        interval: win.rest
        onTriggered: win.moving = false
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!Sharing.windowTargets)
                return;
            const n = event.name;
            if (n === "movewindow" || n === "movewindowv2" || n === "changefloatingmode" || n === "fullscreen" || n === "workspacev2") {
                win.moved();
                Hyprland.refreshToplevels();
            }
        }
    }

    SharingFrames {
        anchors.fill: parent
        frames: win.frames
        windowOpacity: win.moving ? 0 : 1

        Behavior on windowOpacity {
            NumberAnimation {
                duration: win.moving ? 80 : 160
                easing.type: Easing.OutCubic
            }
        }
    }
}
