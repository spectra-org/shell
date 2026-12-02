import QtQuick
import "../../../modules/wallpaper"
import "../../../core"

// One screen's wallpaper picture: decoded at the screen's pixel size,
// fit as configured. Background draws it; the launcher lag probe
// (tools/launcher-test/lag.qml) measures it.
//   wp:         {path, fit} from Wallpaper.forScreen
//   screenSize: the screen's size in pixels (logical size times its scale)
Image {
    id: img

    required property var wp
    property size screenSize: Qt.size(0, 0)

    asynchronous: true
    // Cached so the lockscreen (LockView) reuses this decode and shows at once.
    cache: true
    // Keep the old image up until the new one is ready (no black flash).
    retainWhileLoading: true
    sourceSize: img.wp.fit === "tile" || img.wp.fit === "center" ? undefined : img.screenSize
    fillMode: {
        switch (img.wp.fit) {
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
    source: Wallpaper.fileUrl(img.wp.path)
    // A wallpaper scheme made from this picture starts its colour change on
    // this frame.
    property string shownPath: ""
    onStatusChanged: {
        if (status !== Image.Ready || !img.wp.path || img.wp.path === shownPath)
            return;
        if (shownPath !== "")
            Theme.pictureGone(shownPath);
        shownPath = img.wp.path;
        Theme.pictureShown(shownPath);
    }
    Component.onDestruction: {
        if (shownPath !== "")
            Theme.pictureGone(shownPath);
    }
}
