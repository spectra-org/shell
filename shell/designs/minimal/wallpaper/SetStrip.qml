pragma ComponentBehavior: Bound

import QtQuick
import ".."
import "../../../core"
import "../../../modules/wallpaper"
import "../blocks"

// The wallpaper picker's Sets tab (WSET1, the launcher's wallpaper mode): a carousel of wallpaper sets, each drawn
// as the desk (SetCard), the current one larger and ringed, then a footer
// with its state and Update / Save current as set / Delete. Keys as the
// picture strip's: `key(event)` moves (←/→, Tab, Shift+Tab) and names the
// rest for the host: "escape", "enter", "save" (Ctrl+S). Resting on a set
// previews it on every monitor (Look.pickerPreviewDelay after a move).
//   shown:   the host is shown: on true it starts from the set applied last
//   results: the sets to show (filtered by the search)
//   radius:  the box's corner radius
//   activated(set): a double click on a set
Item {
    id: strip

    property bool shown: false
    property var results: []
    property var screens: WallpaperSets.screens
    property var active: WallpaperSets.active
    property real radius: Look.radiusLarge

    signal activated(var set)

    // Kept by name, so it survives the list arriving or being filtered.
    property string selectedName: ""
    property bool touched: false
    readonly property bool live: shown && touched
    readonly property int current: {
        const i = results.findIndex(s => s.name === selectedName);
        return i >= 0 ? i : 0;
    }
    readonly property var currentSet: results[current] ?? null

    // Every card has the current one's size; the others are drawn scaled.
    readonly property int tileHeight: Math.round(Look.pickerThumbHeight * 0.69)
    readonly property int cellWidth: probe.implicitWidth + 2 * Look.pickerRing
    readonly property int cellHeight: probe.implicitHeight + 2 * Look.pickerRing

    implicitHeight: list.height + Look.spacing + footer.height

    SetCard {
        id: probe
        visible: false
        screens: strip.screens
        tileHeight: strip.tileHeight
    }

    function select(index: int): void {
        if (results.length === 0)
            return;
        const name = results[Math.max(0, Math.min(index, results.length - 1))].name;
        if (name === selectedName)
            return;
        selectedName = name;
        if (live)
            previewSoon();
    }

    function previewSoon(): void {
        if (!settle.running)
            WallpaperSets.preview(currentSet);
        settle.restart();
    }

    Timer {
        id: settle
        interval: Look.pickerPreviewDelay
        onTriggered: {
            if (strip.live)
                WallpaperSets.preview(strip.currentSet);
        }
    }

    function move(delta: int): void {
        touched = true;
        select(current + delta);
    }

    function start(): void {
        touched = false;
        settle.stop();
        selectedName = active?.name ?? results[0]?.name ?? "";
        Qt.callLater(() => list.positionViewAtIndex(strip.current, ListView.Center));
    }

    onShownChanged: {
        touched = false;
        if (shown)
            start();
    }
    Component.onCompleted: {
        if (shown)
            start();
    }
    // The applied set arriving (or changing) moves the selection until the
    // user moved it.
    onActiveChanged: {
        if (shown && !touched && active)
            selectedName = active.name;
    }
    onResultsChanged: {
        if (results.length > 0 && !results.some(s => s.name === selectedName))
            select(0);
    }

    function key(event): string {
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        const k = event.key;
        if (k === Qt.Key_Escape)
            return "escape";
        if (k === Qt.Key_Return || k === Qt.Key_Enter)
            return "enter";
        if (ctrl && k === Qt.Key_S)
            return "save";
        if (k === Qt.Key_Left || k === Qt.Key_Backtab || (ctrl && (k === Qt.Key_H || k === Qt.Key_P || k === Qt.Key_K))) {
            move(-1);
            return "moved";
        }
        if (k === Qt.Key_Right || (k === Qt.Key_Tab && !ctrl) || (ctrl && (k === Qt.Key_L || k === Qt.Key_N || k === Qt.Key_J))) {
            move(1);
            return "moved";
        }
        return "";
    }

    ListView {
        id: list
        width: parent.width
        height: strip.cellHeight
        orientation: ListView.Horizontal
        spacing: Math.round(-strip.cellWidth * (1 - Look.pickerSideScale) / 2) + Look.space.sm
        clip: true
        model: strip.results
        currentIndex: strip.results.length > 0 ? strip.current : -1
        preferredHighlightBegin: (width - strip.cellWidth) / 2
        preferredHighlightEnd: (width + strip.cellWidth) / 2
        highlightRangeMode: ListView.StrictlyEnforceRange
        highlightMoveDuration: 0

        onCurrentIndexChanged: {
            if (moving && currentIndex >= 0 && currentIndex !== strip.current) {
                strip.touched = true;
                strip.select(currentIndex);
            }
        }

        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool isCurrent: ListView.isCurrentItem

            width: strip.cellWidth
            height: strip.cellHeight
            z: isCurrent ? 1 : 0

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    strip.touched = true;
                    strip.select(cell.index);
                }
                onDoubleClicked: strip.activated(cell.modelData)
            }

            Item {
                anchors.fill: parent
                scale: cell.isCurrent ? 1 : Look.pickerSideScale
                Behavior on scale {
                    SmallAnim {}
                }

                SetCard {
                    x: Look.pickerRing
                    y: Look.pickerRing
                    width: parent.width - 2 * Look.pickerRing
                    height: parent.height - 2 * Look.pickerRing
                    set: cell.modelData
                    screens: strip.screens
                    tileHeight: strip.tileHeight
                    roles: cell.isCurrent
                    note: cell.isCurrent ? strip.statusOf(cell.modelData) : ""
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Look.radiusInside(Look.radiusLarge) + Look.pickerRing
                    color: "transparent"
                    border.width: Look.pickerRing
                    border.color: Theme.primary
                    opacity: cell.isCurrent ? 1 : 0
                    Behavior on opacity {
                        SmallAnim {}
                    }
                }
            }
        }
    }

    Label {
        visible: strip.results.length === 0
        anchors.centerIn: list
        role: "body"
        color: Theme.onSurfaceVariant
        text: WallpaperSets.all.length === 0 ? "No sets yet: pick a picture per monitor, then Save current as set" : "No set matches"
    }

    // "showing now", "changed on DP-2", the monitor count.
    function statusOf(set): string {
        const n = Object.keys(set?.placed ?? {}).length;
        const count = n + (n === 1 ? " monitor" : " monitors");
        if (active?.name !== set?.name)
            return count;
        const changed = active.changed ?? [];
        if (changed.length === 0)
            return count + " · showing now";
        return "changed on " + changed.map(c => WallpaperSets.seedLabel(WallpaperSets.roleOf(c), 0)).join(", ");
    }

    readonly property bool changed: currentSet !== null && active?.name === currentSet.name && (active.changed ?? []).length > 0

    Item {
        id: footer
        y: list.height + Look.spacing
        width: parent.width
        height: Look.control.sm

        Label {
            anchors.left: parent.left
            anchors.right: buttons.left
            anchors.rightMargin: Look.spacing
            anchors.verticalCenter: parent.verticalCenter
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            elide: Text.ElideRight
            text: strip.currentSet ? strip.currentSet.name + " · " + strip.statusOf(strip.currentSet) : ""
        }

        Row {
            id: buttons
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.xs

            Button {
                visible: strip.changed && strip.currentSet?.config !== true
                size: "sm"
                icon: "save"
                text: "Update set"
                onClicked: WallpaperSets.save(strip.currentSet.name, strip.currentSet.seed)
            }
            Button {
                size: "sm"
                kind: "tonal"
                icon: "bookmark_add"
                text: "Save current as set"
                onClicked: WallpaperSets.saving = true
            }
            Button {
                visible: strip.currentSet !== null && strip.currentSet.config !== true
                size: "sm"
                kind: "tonal"
                icon: "delete"
                text: "Delete"
                onClicked: WallpaperSets.remove(strip.currentSet.name)
            }
            Chip {
                visible: strip.currentSet?.config === true
                icon: "lock"
                text: "Declared in config"
                kind: "outline"
            }
        }
    }
}
