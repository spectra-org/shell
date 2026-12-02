import QtQuick
import "../shell/core"
import "../shell/modules/wallpaper"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The wallpaper picker (the launcher's wallpaper mode, field on top) on
// a floating box without the launcher's frame. Gallery only.
//   results, wallTab, sets, screens, saving, targets, target
Surface {
    id: root

    property var results: []
    property string wallTab: "pictures"
    property var sets: []
    property var screens: WallpaperSets.screens
    property bool saving: false
    property var targets: ["", "DP-1", "DP-2", "DP-3"]
    property string target: "DP-1"

    radius: Look.launcherRadius
    floating: true
    height: content.implicitHeight + 2 * Look.padding

    LauncherPanelContent {
        id: content
        x: Look.padding
        y: Look.padding
        width: parent.width - 2 * Look.padding
        mode: "wallpapers"
        shown: true
        results: root.results
        wallTab: root.wallTab
        sets: root.sets
        screens: root.screens
        saving: root.saving
        targets: root.targets
        target: root.target
    }
}
