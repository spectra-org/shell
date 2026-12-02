import QtQuick
import QtQuick.Effects

// The desktop as the lock starts from it: this screen's snapshot from LockShots
// (taken before the session lock engaged), or else its wallpaper. Loaded
// synchronously, so it is in the surface's first frame (a lock surface can't be
// transparent: anything not drawn is black). The wallpaper uses the wallpaper
// layer's decode size and fit, so it comes from the pixmap cache. `blur`, `dim`,
// `radius` and `scale` are driven by LockMotion.
Item {
    id: desk

    // The image's url ("" for none), the screen it is of, and whether it is
    // a snapshot (else the wallpaper).
    property string url: ""
    property string shotName: ""
    property bool isShot: false
    // The wallpaper layer's decode size and fit (Background.qml).
    property var imageSize: undefined
    property string wallFit: "cover"
    // The wallpaper's url, taken when the snapshot doesn't load.
    property string fallbackUrl: ""
    readonly property bool ready: url !== "" && img.status === Image.Ready
    readonly property int imageWidth: img.implicitWidth
    readonly property int imageHeight: img.implicitHeight

    // 0..1 of the effect's maximum.
    property real blur: 0
    // 0..1: how much darker than the desktop.
    property real dim: 0
    property real radius: 0

    transformOrigin: Item.Center

    function useFallback() {
        if (!isShot || img.status !== Image.Error)
            return;
        isShot = false;
        url = fallbackUrl;
    }

    Image {
        id: img
        anchors.fill: parent
        asynchronous: false
        source: desk.url
        cache: !desk.isShot
        visible: desk.ready
        onStatusChanged: {
            // Deferred: a source changed inside its own status handler is not
            // loaded.
            if (status === Image.Error && desk.isShot)
                Qt.callLater(desk.useFallback);
        }
        sourceSize: desk.isShot || desk.wallFit === "tile" || desk.wallFit === "center" ? undefined : desk.imageSize
        fillMode: {
            if (desk.isShot)
                return Image.Stretch;
            switch (desk.wallFit) {
            case "contain":
                return Image.PreserveAspectFit;
            case "center":
                return Image.Pad;
            case "tile":
                return Image.Tile;
            default:
                return Image.PreserveAspectCrop;
            }
        }

        layer.enabled: desk.ready
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            blurEnabled: desk.blur > 0
            blurMax: 64
            blur: desk.blur
            brightness: -desk.dim
            maskEnabled: desk.radius > 0
            maskSource: mask
        }
    }

    // The rounded corners while it is pushed back ("push" motion).
    Rectangle {
        id: mask
        anchors.fill: parent
        radius: desk.radius
        visible: false
        layer.enabled: true
    }
}
