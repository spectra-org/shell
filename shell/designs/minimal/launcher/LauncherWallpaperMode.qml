pragma ComponentBehavior: Bound

import QtQuick
import ".."
import "../../../core"
import "../../../modules/launcher"
import "../../../modules/wallpaper"
import "../blocks"
import "../wallpaper"

// The launcher's wallpaper mode, the one wallpaper picker (095, 128): a
// header with the monitor chips (LauncherTargets; Pictures tab) and the
// "Pictures | Sets" switch, then the picture strip (WallpaperStrip) or the
// sets drawn as the desk (SetStrip). The launcher's field is its search;
// the save sheet sits over the whole launcher (LauncherPanelContent).
// `key(event)` takes the mode's keys and says whether it used the key:
// Ctrl+Tab flips the tab, Ctrl+S opens the save sheet, Enter applies, Esc
// reverts and closes, ←/→, Tab, Shift+Tab, Ctrl+H/L/J/K/N/P move, ↓/↑
// switch the target (Pictures).
//   shown:   the mode is shown (the strips start from what shows now)
//   results: the ranked pictures; sets: the sets (default: live)
//   tab:     "pictures" | "sets" (default: live)
//   screens: the monitors left to right (default: live)
//   targets, target: the monitor chips (default: live)
//   screenName: the launcher's monitor (the strip starts from it for All)
//   radius:  the box's corner radius
Item {
    id: mode

    property bool shown: false
    property var results: []
    property var sets: LauncherWallpapers.sets
    property string tab: WallpaperSets.tab
    property var screens: WallpaperSets.screens
    property var targets: LauncherWallpapers.targets
    property string target: LauncherWallpapers.target
    property string screenName: Launcher.screenName
    property real radius: Look.launcherRadius

    readonly property bool setsTab: tab === "sets"
    readonly property int gap: Look.space.md

    implicitHeight: header.height + gap + (setsTab ? setStrip.height : strip.height)

    function key(event): bool {
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
            LauncherWallpapers.flip();
            return true;
        }
        if (setsTab) {
            switch (setStrip.key(event)) {
            case "escape":
                Launcher.hide();
                return true;
            case "enter":
                LauncherWallpapers.applySet(setStrip.currentSet);
                return true;
            case "save":
                WallpaperSets.saving = true;
                return true;
            case "moved":
                return true;
            }
            return false;
        }
        switch (strip.key(event)) {
        case "escape":
            Launcher.hide();
            return true;
        case "enter":
            LauncherWallpapers.apply(strip.currentPath);
            return true;
        case "down":
            LauncherWallpapers.cycle(1);
            return true;
        case "up":
            LauncherWallpapers.cycle(-1);
            return true;
        case "moved":
            return true;
        }
        if (ctrl && event.key === Qt.Key_S) {
            WallpaperSets.saving = true;
            return true;
        }
        return false;
    }

    // Typing a search counts as touching the strips: they preview.
    Connections {
        target: Launcher
        function onRestChanged() {
            if (mode.shown) {
                strip.touched = true;
                setStrip.touched = true;
            }
        }
    }

    Item {
        id: header
        width: parent.width
        height: Math.max(targetRow.implicitHeight, tabs.implicitHeight)

        LauncherTargets {
            id: targetRow
            visible: !mode.setsTab
            x: Look.space.sm
            width: flipHint.x - x - Look.spacing
            anchors.verticalCenter: parent.verticalCenter
            targets: mode.targets
            target: mode.target
        }

        Label {
            visible: mode.setsTab
            x: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            text: "One picture per monitor · Ctrl+S saves what shows now"
        }

        Label {
            id: flipHint
            anchors.right: tabs.left
            anchors.rightMargin: Look.spacing
            anchors.verticalCenter: parent.verticalCenter
            role: "bodySmall"
            color: Theme.outline
            text: "Ctrl+Tab"
        }

        Segmented {
            id: tabs
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            interactive: true
            options: [
                {
                    icon: "image",
                    text: "Pictures"
                },
                {
                    icon: "view_week",
                    text: "Sets"
                }
            ]
            current: mode.setsTab ? 1 : 0
            onPicked: i => {
                if ((i === 1) !== mode.setsTab)
                    LauncherWallpapers.flip();
            }
        }
    }

    WallpaperStrip {
        id: strip
        visible: !mode.setsTab
        y: header.height + mode.gap
        width: parent.width
        shown: mode.shown && !mode.setsTab
        results: mode.results
        screenName: mode.target !== "" ? mode.target : mode.screenName
        radius: mode.radius
        onActivated: path => LauncherWallpapers.apply(path)
    }

    SetStrip {
        id: setStrip
        visible: mode.setsTab
        y: header.height + mode.gap
        width: parent.width
        shown: mode.shown && mode.setsTab
        results: mode.sets
        screens: mode.screens
        radius: mode.radius
        onActivated: set => LauncherWallpapers.applySet(set)
    }
}
