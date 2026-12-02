import Quickshell
import QtQuick
import Quickshell.Wayland
import "../../modules/wallpaper"
import "../../core"
import "wallpaper"

// Wallpaper for one screen. Black while the daemon sends a null path; no
// layer at all while it has no entry for this screen (disabled, or no
// daemon and no cached state yet).
PanelWindow {
    id: bg

    // {path, fit, present} from Wallpaper.forScreen.
    required property var wp
    // Logical size times this, so scaled monitors get a sharp image.
    readonly property real dpr: bg.screen?.devicePixelRatio ?? 1

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "spectra-wallpaper"
    // Hidden, not destroyed, so this window stays the same object. `remap`:
    // mapped again once after a fullscreen start (FullscreenRemap).
    // Mapped once its first image is decoded (or there is none), so its
    // first frame is the wallpaper, not the scrim; later changes keep the old
    // image up while the new one loads (retainWhileLoading).
    visible: bg.wp.present === true && !remap.hold && (bg.painted || !bg.wp.path || img.status === Image.Ready || img.status === Image.Error)
    property bool painted: false
    color: Theme.scrim

    FullscreenRemap {
        id: remap
        window: bg
    }

    // Before the wallpaper image, so it covers the copy.
    LockShot {
        anchors.fill: parent
        screen: bg.screen
        live: bg.visible
    }

    WallpaperImage {
        id: img
        anchors.fill: parent
        wp: bg.wp
        screenSize: Qt.size((bg.screen?.width ?? 0) * bg.dpr, (bg.screen?.height ?? 0) * bg.dpr)
        onStatusChanged: {
            if (status === Image.Ready || status === Image.Error)
                bg.painted = true;
            if (status === Image.Ready)
                Daemon.probe("wallpaper image ready");
        }
    }
}
