pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import ".."
import "../../../core"
import "../blocks"

// The launcher's rows (051, after Caelestia's launcher list; Caelestia
// shell, GPL-3.0): at most `maxRows` LauncherRows, the selection a
// highlight that slides between them (tint: a light onSurface tint;
// filled: a secondaryContainer pill); rows move as the results change.
//   results, current: the rows and the selected index (LauncherPanelContent)
//   repeating:        key repeat: the selection jumps
//   look, favourites, pendingId, leftS, fraction: as LauncherPanelContent's
StyledListView {
    id: list

    property var results: []
    property int current: 0
    property int maxRows: 1
    property int rowHeight: Look.launcherRowHeight
    property string look: "tint"
    property bool repeating: false
    property var favourites
    property string pendingId: ""
    property int leftS: 0
    property real fraction: 0

    // A row was clicked.
    signal picked(int index, var row)

    readonly property int rows: Math.min(count, maxRows)
    height: rows * rowHeight + Math.max(0, rows - 1) * spacing
    spacing: Look.space.xs
    clip: true
    interactive: count > maxRows
    boundsBehavior: Flickable.StopAtBounds
    // Rows keyed by id: a changed list keeps the rows it still has (no
    // flicker) instead of rebuilding them all.
    model: ScriptModel {
        values: list.results
        objectProp: "id"
    }
    // The selection is the row at `current`. Set, not bound: ListView
    // moves its current row along with a moved app when the list
    // reorders, so it is set again after every change.
    Component.onCompleted: currentIndex = current
    onCountChanged: Qt.callLater(() => list.currentIndex = list.current)
    onResultsChanged: Qt.callLater(() => list.currentIndex = list.current)
    onCurrentChanged: currentIndex = current

    // The selection slides (Caelestia's highlight) and the view keeps it
    // in range; on key repeat it jumps.
    highlightFollowsCurrentItem: false
    highlightRangeMode: ListView.ApplyRange
    preferredHighlightBegin: 0
    preferredHighlightEnd: height
    highlight: Rectangle {
        y: list.currentItem?.y ?? 0
        width: list.width
        height: list.rowHeight
        radius: Look.launcherRowRadius
        color: list.look === "filled" ? Theme.secondaryContainer : Theme.onSurface
        opacity: list.look === "filled" ? 1 : Look.stateLayer.hover

        Behavior on y {
            enabled: !list.repeating
            SpatialAnim {}
        }
    }

    // Rows move into place (Caelestia's list motion) but don't fade (you:
    // fading "looks weird"); new and removed rows come and go at once.
    move: Transition {
        SpatialAnim {
            property: "y"
        }
    }
    addDisplaced: Transition {
        SmallAnim {
            property: "y"
        }
    }
    displaced: Transition {
        SpatialAnim {
            property: "y"
        }
    }

    delegate: LauncherRow {
        id: item
        required property var modelData
        required property int index

        readonly property bool chosen: index === list.current

        row: modelData
        width: ListView.view.width
        height: list.rowHeight
        filledPick: chosen && list.look === "filled"
        favourite: list.favourites?.has(modelData?.id) ?? false
        pending: modelData?.cmd !== undefined && modelData.cmd.id === list.pendingId
        leftS: list.leftS
        fraction: list.fraction
        onClicked: list.picked(index, modelData)
    }
}
