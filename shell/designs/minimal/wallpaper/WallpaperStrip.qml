pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Widgets
import QtQuick
import ".."
import "../../../core"
import "../../../modules/wallpaper"
import "../blocks"

// The wallpaper picker's strip (after Caelestia's), the Pictures tab of
// the launcher's wallpaper mode (LauncherWallpaperMode): a carousel with
// the current picture larger and ringed, then the picture's name.
// Set `width`; the height follows. Its keys are the picker's: `key(event)`
// moves (←, Shift+Tab, Ctrl+H/K/P back; →, Tab, Ctrl+L/J/N on) and names
// the rest for the host: "escape", "enter", "up", "down" (the target: ↑/↓
// switch it) ("" = not the strip's).
// Smooth under key repeat: the live preview (a full-size
// decode per screen) follows only once the selection rests
// Look.pickerPreviewDelay ms (the first move of a burst previews at once);
// thumbnails come from the daemon's cache (`thumbs`), placeholders until
// they are made; delegates are reused and the neighbours kept loaded.
//   shown:       the host is shown: on true it starts from `screenName`'s
//                picture; it previews only while shown and after a move
//                or `touched` (the host sets it when the search is typed in)
//   results:     ranked pictures ({path, rel})
//   thumbs:      {path: thumbnail file, "" while being made}; a picture
//                not in it is decoded itself (no cache: off, failed, tests)
//   showChoices: the footer's "Sharing" and "Private" chips
//                (and badges; only with `[wallpaper] picker_choices`)
//   radius:      the box's corner radius (the thumbnails sit one step in)
//   activated(path): a double click on a picture
Item {
    id: strip

    property bool shown: false
    property var results: []
    property var thumbs: Wallpaper.thumbs
    property string screenName: Wallpaper.screenName
    property bool showChoices: true
    property real radius: Look.radiusLarge

    signal activated(string path)

    readonly property int thumbWidth: Look.pickerThumbWidth
    readonly property int thumbHeight: Look.pickerThumbHeight
    // One carousel cell: the current picture plus its ring.
    readonly property int cellWidth: thumbWidth + 2 * Look.pickerRing
    readonly property int cellHeight: thumbHeight + 2 * Look.pickerRing
    // The selection is kept by path, so it survives the list arriving or
    // being filtered; the index follows it.
    property string selectedPath: ""
    // Until the user moves or types, nothing is previewed: opening alone
    // never changes what the screens show.
    property bool touched: false
    // Only a shown strip previews; hidden ones on other screens never do.
    readonly property bool live: shown && touched
    // Only the rows that are pictures: the launcher hands its rows over
    // while its mode changes, so for one update they can still be app or
    // command rows (no path; "Unable to assign [undefined] to QString").
    readonly property var pictures: (results ?? []).filter(r => typeof r?.path === "string")
    readonly property int current: {
        const i = pictures.findIndex(r => r.path === selectedPath);
        return i >= 0 ? i : 0;
    }
    readonly property string currentPath: pictures[current]?.path ?? ""

    implicitHeight: list.height + Look.spacing + footer.height

    onPicturesChanged: {
        if (pictures.length === 0) {
            if (live)
                Wallpaper.preview(null);
            return;
        }
        if (!pictures.some(r => r.path === selectedPath))
            select(0);
        else if (live)
            previewSoon();
    }

    function select(index) {
        if (pictures.length === 0)
            return;
        const path = pictures[Math.max(0, Math.min(index, pictures.length - 1))].path;
        if (path === selectedPath)
            return;
        selectedPath = path;
        if (live)
            previewSoon();
    }

    // The first move of a burst previews at once, the rest once it rests.
    function previewSoon(): void {
        if (!settle.running && Wallpaper.previewPath !== selectedPath)
            Wallpaper.preview(selectedPath);
        settle.restart();
    }

    Timer {
        id: settle
        interval: Look.pickerPreviewDelay
        onTriggered: {
            if (strip.live && Wallpaper.previewPath !== strip.selectedPath)
                Wallpaper.preview(strip.selectedPath);
        }
    }

    function move(delta) {
        touched = true;
        select(current + delta);
    }

    function start(): void {
        touched = false;
        settle.stop();
        selectedPath = Wallpaper.forScreen(strip.screenName).path ?? "";
        Qt.callLater(list.place);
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

    // The picker's keys: moves are the strip's, the rest is named.
    function key(event): string {
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        const k = event.key;
        if (k === Qt.Key_Escape)
            return "escape";
        if (k === Qt.Key_Return || k === Qt.Key_Enter)
            return "enter";
        if (k === Qt.Key_Up)
            return "up";
        if (k === Qt.Key_Down)
            return "down";
        if (k === Qt.Key_Left || k === Qt.Key_Backtab || (ctrl && (k === Qt.Key_H || k === Qt.Key_P || k === Qt.Key_K))) {
            move(-1);
            return "moved";
        }
        if (k === Qt.Key_Right || k === Qt.Key_Tab || (ctrl && (k === Qt.Key_L || k === Qt.Key_N || k === Qt.Key_J))) {
            move(1);
            return "moved";
        }
        return "";
    }

    // Every cell has the current picture's size, so the layout never
    // changes with the selection; the others are drawn scaled down.
    ListView {
        id: list
        width: parent.width
        height: strip.cellHeight
        orientation: ListView.Horizontal
        spacing: Math.round(-strip.thumbWidth * (1 - Look.pickerSideScale) / 2) + Look.space.sm
        clip: true
        // Keyed by path: a new list (a thumbnail made, a search) keeps the
        // cells it still has instead of rebuilding the strip.
        model: ScriptModel {
            values: strip.pictures
            objectProp: "path"
        }
        reuseItems: true
        // A strip's width of cells on each side stays made and loaded.
        cacheBuffer: Math.max(0, width)
        // The view moves its index along when rows are added or removed
        // before it (a new list arriving after the selection was set), which
        // `strip.current` alone never re-evaluates for: the ring and the
        // scroll then sit on another picture. So it is set again on every
        // count change, and after any other drift (`resync`).
        // -1 while empty (the launcher outside its wallpaper mode): index 0
        // on an empty list leaves a stale current item, and the next width
        // change crashes qs in ListView's fixup (StrictlyEnforceRange).
        property int resync: 0
        currentIndex: resync >= 0 && strip.pictures.length > 0 ? strip.current : -1
        // The rows match the pictures and the view sits elsewhere.
        readonly property bool drifted: count > 0 && count === strip.pictures.length && currentIndex !== strip.current
        // A search that leaves the index as it was (0 → 0) moves no view:
        // the current picture is scrolled back to the middle by hand.
        function place(): void {
            if (drifted)
                resync++;
            if (count > 0 && currentIndex >= 0)
                positionViewAtIndex(currentIndex, ListView.Center);
        }
        onCountChanged: Qt.callLater(place)
        preferredHighlightBegin: (width - strip.cellWidth) / 2
        preferredHighlightEnd: (width + strip.cellWidth) / 2
        highlightRangeMode: ListView.StrictlyEnforceRange
        // Jump, don't animate: the default scroll speed falls behind key repeat.
        highlightMoveDuration: 0

        // Dragging or scrolling the strip moves the selection too.
        onCurrentIndexChanged: {
            if (moving && currentIndex >= 0 && currentIndex !== strip.current) {
                strip.touched = true;
                strip.select(currentIndex);
            } else if (!moving && drifted) {
                Qt.callLater(place);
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
                onDoubleClicked: strip.activated(cell.modelData.path)
            }

            Item {
                anchors.fill: parent
                scale: cell.isCurrent ? 1 : Look.pickerSideScale
                Behavior on scale {
                    SmallAnim {}
                }

                ClippingRectangle {
                    x: Look.pickerRing
                    y: Look.pickerRing
                    width: strip.thumbWidth
                    height: strip.thumbHeight
                    radius: Look.radiusInside(strip.radius)
                    color: Theme.surfaceContainerHigh

                    // The cached thumbnail; while it is made, the
                    // placeholder (this rectangle's colour); without a
                    // cache, the picture itself at thumbnail size.
                    Image {
                        readonly property var thumb: strip.thumbs[cell.modelData.path]
                        anchors.fill: parent
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: strip.thumbWidth
                        sourceSize.height: strip.thumbHeight
                        source: thumb === undefined ? Wallpaper.fileUrl(cell.modelData.path) : Wallpaper.fileUrl(thumb)
                    }

                    // Badges: the sharing wallpaper, a private picture.
                    Row {
                        visible: strip.showChoices && Wallpaper.choicesOn
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: Look.space.xs
                        spacing: Look.space.xs
                        Repeater {
                            model: [cell.modelData.path === Wallpaper.sharingPath ? "shield" : "", cell.modelData.private === true ? "visibility_off" : ""].filter(n => n !== "")
                            Rectangle {
                                required property string modelData
                                width: Look.icon.lg
                                height: Look.icon.lg
                                radius: Look.radiusFull
                                color: Theme.primary
                                Icon {
                                    anchors.centerIn: parent
                                    name: parent.modelData
                                    size: Look.icon.sm
                                    filled: true
                                    color: Theme.onPrimary
                                }
                            }
                        }
                    }
                }

                // The current picture's ring, faded in.
                Rectangle {
                    anchors.fill: parent
                    radius: Look.radiusInside(strip.radius) + Look.pickerRing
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

    // The current picture's name (and its remembered choices).
    Item {
        id: footer
        y: list.height + Look.spacing
        width: parent.width
        height: Look.control.md

        Label {
            anchors.left: parent.left
            anchors.right: choices.left
            anchors.rightMargin: Look.spacing
            anchors.verticalCenter: parent.verticalCenter
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            elide: Text.ElideMiddle
            text: strip.pictures[strip.current]?.rel ?? ""
        }

        // WP1 (120): the remembered choices for the current picture: the
        // sharing-mode wallpaper, and its folder private (the config's
        // private folders show locked).
        Row {
            id: choices
            readonly property var pic: strip.pictures[strip.current] ?? null
            readonly property string rel: pic?.rel ?? ""
            readonly property string folder: Wallpaper.folderOf(rel)
            readonly property string covering: Wallpaper.privateEntry(rel)
            readonly property bool isPrivate: pic?.private === true
            readonly property bool locked: isPrivate && Wallpaper.privateConfig.includes(covering)
            readonly property bool isSharing: pic !== null && Wallpaper.sharingPath === pic.path

            visible: strip.showChoices && Wallpaper.choicesOn && pic !== null
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.xs
            width: visible ? implicitWidth : 0

            Chip {
                // A private picture is never the safe one a share shows.
                visible: !choices.isPrivate || choices.isSharing
                icon: "shield"
                text: "Sharing"
                kind: choices.isSharing ? "accent" : "outline"
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Wallpaper.setSharing(choices.pic.path, !choices.isSharing)
                }
            }
            Chip {
                visible: choices.folder !== "" || choices.isPrivate
                icon: choices.locked ? "lock" : choices.isPrivate ? "visibility_off" : "visibility"
                text: "Private · " + (choices.isPrivate ? choices.covering : choices.folder)
                kind: choices.isPrivate ? "accent" : "outline"
                opacity: choices.locked ? 0.7 : 1
                MouseArea {
                    anchors.fill: parent
                    enabled: !choices.locked
                    cursorShape: choices.locked ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: Wallpaper.setPrivate(choices.isPrivate ? choices.covering : choices.folder, !choices.isPrivate)
                }
            }
        }
    }
}
