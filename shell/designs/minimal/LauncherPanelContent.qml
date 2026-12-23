pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/launcher"
import "../../modules/wallpaper"
import "blocks"
import "launcher"
import "wallpaper"

// App launcher (051, after Caelestia's launcher; Caelestia shell,
// GPL-3.0): a search field and a list of rows (LauncherList of LauncherRow: apps,
// commands, the calculator, wallpapers), at most Look.launcherMaxRows and
// never taller than `maxHeight`. The selection slides between rows (tint: a
// light onSurface tint; filled: a secondaryContainer pill); rows move as
// the results change; no results: LauncherEmpty; the commands hint: LauncherHint. The
// wallpaper mode (095, 128) is the wallpaper picker
// (LauncherWallpaperMode: chips, Pictures | Sets, the strips) in place of
// the rows, its save sheet (SaveSetSheet) over the dimmed box. No
// background and no padding: LauncherFrame puts it in its place. Width: set `width` (Look.launcherWidth); the height is its
// implicitHeight.
//   results:       the rows (default: live)
//   mode:          "apps" | "commands" | "wallpapers" | "calc" (default live)
//   shown:         the launcher is shown: selects the first row and focuses
//                  the field when it turns true
//   look:          "tint" | "filled" (default Launcher.look)
//   favourites:    a Set of desktop ids with a heart (default Launcher's)
//   fieldAtBottom: the field under the list (a drawer on the bottom edge);
//                  the best match stays on top, as in Caelestia
//   maxHeight:     the most height the launcher may take (rows give way)
//   pendingId, leftS, fraction: the countdown (default LauncherCommands')
//   targets, target: the wallpaper mode's monitors (default live)
//   wallTab, sets, screens, saving: its tab, sets, monitors and save
//                  sheet (default live)
Item {
    id: box

    property var results: Launcher.results
    property string mode: Launcher.mode
    property bool shown: false
    property string look: Launcher.look
    property var favourites: Launcher.favourites
    property bool fieldAtBottom: false
    property real maxHeight: Infinity
    property string pendingId: LauncherCommands.pendingId
    property int leftS: LauncherCommands.leftS
    property real fraction: LauncherCommands.left / LauncherCommands.countdownS
    property var targets: LauncherWallpapers.targets
    property string target: LauncherWallpapers.target
    property string wallTab: WallpaperSets.tab
    property var sets: LauncherWallpapers.sets
    property var screens: WallpaperSets.screens
    property bool saving: WallpaperSets.saving

    property string hint: Launcher.hint
    readonly property bool picking: LauncherPlugins.pick !== null
    readonly property int hintHeight: hint !== "" && !walls && !empty ? Look.space.xl : 0
    readonly property bool walls: mode === "wallpapers"
    readonly property int rowHeight: Look.launcherRowHeight
    readonly property int gap: Look.space.md
    readonly property int maxRows: Math.max(1, Math.min(Look.launcherMaxRows, Math.floor((maxHeight - input.height - gap + list.spacing) / (rowHeight + list.spacing))))
    readonly property bool empty: results.length === 0
    // The row the user picked, clamped to the list. A new search selects the
    // first row; when the list changes for another reason (a rescan of the
    // installed apps) the selected row stays selected.
    property int selected: 0
    property string selectedId: ""
    readonly property int current: Math.max(0, Math.min(selected, results.length - 1))
    // Key repeat: the selection jumps (a slide would fall behind).
    property bool repeating: false

    function select(index) {
        selected = Math.max(0, Math.min(index, results.length - 1));
        selectedId = results[selected]?.id ?? "";
    }

    onResultsChanged: {
        const keep = selectedId === "" ? -1 : results.findIndex(e => e.id === selectedId);
        select(keep >= 0 ? keep : selected);
    }
    Connections {
        target: Launcher
        // Clear, don't read the results here: they may not have caught up
        // with the new query yet. The next results change picks row 0's id.
        function onQueryChanged() {
            box.selected = 0;
            box.selectedId = "";
        }
    }

    function move(delta) {
        select(current + delta);
    }

    function activateCurrent() {
        if (results.length > 0)
            Launcher.activate(results[current]);
    }

    function _opened(): void {
        repeating = false;
        select(0);
        list.reset();
        input.forceActiveFocus();
    }
    onShownChanged: {
        if (shown)
            _opened();
    }
    onSavingChanged: {
        if (!saving && shown)
            input.forceActiveFocus();
    }
    // Made while shown (the bar place loads it on open).
    Component.onCompleted: {
        if (shown)
            _opened();
    }

    implicitWidth: Look.launcherWidth
    // The save sheet needs room: the box grows to hold it.
    implicitHeight: walls ? Math.max(input.height + gap + wallMode.implicitHeight, saving ? sheet.height + 2 * Look.space.md : 0) : input.height + gap + (empty ? Look.launcherEmptyHeight : list.height + hintHeight)

    // Clicks between the rows stay in the launcher.
    MouseArea {
        anchors.fill: parent
    }

    Field {
        id: input
        y: box.fieldAtBottom ? box.height - height : 0
        width: parent.width
        icon: box.picking ? LauncherPlugins.pick.icon : ({
                commands: "terminal",
                wallpapers: "wallpaper",
                calc: "calculate"
            })[box.mode] ?? "search"
        placeholder: box.picking ? LauncherPlugins.pick.name + " · type to filter, Esc back" : "Search apps · \"" + Launcher.prefix + "\" for commands"
        ring: false
        focus: true
        text: Launcher.query

        onTextChanged: {
            if (Launcher.query !== text)
                Launcher.query = text;
        }

        // As on master (051): Down, Tab, Ctrl+J/N go to the next result, Up,
        // Shift+Tab, Ctrl+K/P back, Enter, Esc; Left/Right stay the field's.
        // The wallpaper mode has the picker's keys (LauncherWallpaperMode).
        // Esc stops a countdown before it closes.
        onKeyPressed: event => {
            if (box.walls) {
                if (wallMode.key(event))
                    event.accepted = true;
                return;
            }
            const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
            let step = 0;
            if (event.key === Qt.Key_Escape) {
                if (box.picking)
                    Launcher.query = LauncherPlugins.back();
                else if (LauncherCommands.pendingId !== "")
                    LauncherCommands.cancel();
                else
                    Launcher.hide();
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                box.activateCurrent();
            } else if (event.key === Qt.Key_Up || (ctrl && (event.key === Qt.Key_K || event.key === Qt.Key_P))) {
                step = -1;
            } else if (event.key === Qt.Key_Down || (ctrl && (event.key === Qt.Key_J || event.key === Qt.Key_N))) {
                step = 1;
            } else if (event.key === Qt.Key_Backtab) {
                step = -1;
            } else if (event.key === Qt.Key_Tab && box.hint !== "") {
                Launcher.intoCommands();
            } else if (event.key === Qt.Key_Tab) {
                step = 1;
            } else {
                return;
            }
            if (step !== 0) {
                LauncherCommands.cancel();
                box.repeating = event.isAutoRepeat;
                box.move(step);
            }
            event.accepted = true;
        }
    }

    LauncherWallpaperMode {
        id: wallMode
        visible: box.walls
        y: box.fieldAtBottom ? box.height - input.height - box.gap - height : input.height + box.gap
        width: parent.width
        height: implicitHeight
        shown: box.shown && box.walls
        results: box.walls ? box.results : []
        sets: box.sets
        tab: box.wallTab
        screens: box.screens
        targets: box.targets
        target: box.target
    }

    LauncherList {
        id: list
        y: box.fieldAtBottom ? 0 : input.height + box.gap
        width: parent.width
        visible: !box.walls && !box.empty
        results: box.walls ? [] : box.results
        current: box.current
        maxRows: box.maxRows
        rowHeight: box.rowHeight
        look: box.look
        repeating: box.repeating
        favourites: box.favourites
        pendingId: box.pendingId
        leftS: box.leftS
        fraction: box.fraction
        onPicked: (index, row) => {
            box.select(index);
            Launcher.activate(row);
        }
    }

    LauncherHint {
        visible: box.hintHeight > 0
        x: Look.space.md
        y: list.y + list.height + (box.hintHeight - height) / 2
        text: box.hint
    }

    LauncherEmpty {
        anchors.horizontalCenter: parent.horizontalCenter
        y: (box.fieldAtBottom ? 0 : input.height + box.gap) + (Look.launcherEmptyHeight - height) / 2
        empty: box.empty && !box.walls
    }

    // WSAVE2: the save sheet over the dimmed box, its foot on the box's.
    Rectangle {
        visible: box.walls && box.saving
        anchors.fill: parent
        anchors.margins: -Look.padding
        radius: Look.launcherRadius
        color: Theme.scrim
        opacity: 0.55
        MouseArea {
            anchors.fill: parent
            onClicked: WallpaperSets.saving = false
        }
    }

    SaveSetSheet {
        id: sheet
        visible: box.walls && box.saving
        shown: box.walls && box.saving
        screens: box.screens
        width: Math.min(box.width - 2 * Look.space.xxl, Look.launcherWidth)
        anchors.horizontalCenter: parent.horizontalCenter
        y: box.height - height
    }
}
