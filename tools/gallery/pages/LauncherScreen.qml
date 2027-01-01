import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/launcher"

// A fake screen for the launcher pages: a desktop, the bar along an
// edge (none: bar false) and the launcher frame, open, at `position`.
// Gallery only.
//   label, position, look, results, bar, atRight; mode, pendingId, leftS,
//   fraction, targets, target
Column {
    id: root

    property string label: ""
    property string position: "bottom"
    property string look: "tint"
    property var results: FakeLauncher.launcherResults
    property bool bar: true
    property bool atRight: false
    property string mode: Launcher.mode
    property string pendingId: ""
    property int leftS: 0
    property real fraction: 0
    property var targets: []
    property string target: ""
    property int screenWidth: 740
    property int screenHeight: 520

    spacing: Look.space.sm

    Label {
        role: "caption"
        text: root.label
    }

    Rectangle {
        Component.onCompleted: if (root.label !== "")
            Cells.add(root.label, this)
        width: root.screenWidth
        height: root.screenHeight
        radius: Look.radiusSmall
        // A desktop tone none of the bar levels use, so the joints show.
        color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
        clip: true

        Surface {
            visible: root.bar
            x: root.atRight ? parent.width - width - Look.barMargin : Look.barMargin
            y: Look.barMargin
            width: Look.barWidth
            height: parent.height - 2 * Look.barMargin
            level: Look.barLevel
            radius: Look.barFloating ? Look.radiusFull : 0
        }

        LauncherFrame {
            anchors.fill: parent
            position: root.position
            look: root.look
            results: root.results
            favourites: FakeLauncher.launcherFavourites
            atRight: root.atRight
            mode: root.mode
            pendingId: root.pendingId
            leftS: root.leftS
            fraction: root.fraction
            targets: root.targets
            target: root.target
            reserve: root.bar ? Look.barWidth + 2 * Look.barMargin : 0
            shown: true
        }

        // The screen's outline (gallery only).
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: Look.stroke.hairline
            border.color: Theme.outline
        }
    }
}
