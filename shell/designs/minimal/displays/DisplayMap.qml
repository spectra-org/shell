import QtQuick
import "../../../core"
import "../../../modules/displays"
import "../../../modules/displays/draft.js" as Draft
import ".."
import "../blocks"

// The map (182 DS1): the draft's monitors at their logical size and place,
// scaled to fit. Drag one to move it (the daemon snaps it on release), click
// to select it. A monitor showing another is a dashed frame inside that one;
// one turned off an outline where it was. The main one has a line on top.
Rectangle {
    id: root

    readonly property var draft: Displays.draft
    readonly property var shown: draft.filter(s => !s.mirror || !s.enabled)
    readonly property var rects: shown.map(s => {
        const l = Draft.logical(s);
        return [s.x, s.y, l[0], l[1]];
    })
    readonly property real x0: Math.min(...rects.map(r => r[0]), 0)
    readonly property real y0: Math.min(...rects.map(r => r[1]), 0)
    readonly property real x1: Math.max(...rects.map(r => r[0] + r[2]), 1)
    readonly property real y1: Math.max(...rects.map(r => r[1] + r[3]), 1)
    readonly property real pad: Look.space.xl
    readonly property real k: Math.min((width - 2 * pad) / (x1 - x0), (height - 2 * pad) / (y1 - y0))
    readonly property real ox: (width - (x1 - x0) * k) / 2
    readonly property real oy: (height - (y1 - y0) * k) / 2

    implicitHeight: 168
    radius: Look.radiusNormal
    color: Theme.surface
    clip: true

    Repeater {
        model: root.draft

        Item {
            id: box

            required property var modelData
            readonly property var out: Displays.output(modelData.output)
            readonly property var target: modelData.mirror ? root.draft.find(s => s.output === modelData.mirror) ?? null : null
            readonly property bool mirroring: modelData.enabled && target !== null
            readonly property var place: mirroring ? target : modelData
            readonly property var size: Draft.logical(place)
            readonly property bool picked: Displays.selected === modelData.output
            property real dx: 0
            property real dy: 0

            x: root.ox + (place.x - root.x0) * root.k + dx + (mirroring ? Look.space.sm : 0)
            y: root.oy + (place.y - root.y0) * root.k + dy + (mirroring ? Look.space.sm : 0)
            width: size[0] * root.k - (mirroring ? 2 * Look.space.sm : 0)
            height: size[1] * root.k - (mirroring ? 2 * Look.space.sm : 0)
            z: picked ? 2 : mirroring ? 1 : 0

            Rectangle {
                anchors.fill: parent
                visible: !box.mirroring
                radius: Look.radiusSmall
                color: !box.modelData.enabled ? "transparent" : box.picked ? Theme.primaryContainer : Theme.surfaceContainerHighest
                opacity: box.modelData.enabled ? 1 : 0.7
                border.width: box.picked ? Look.stroke.ring : Look.stroke.hairline
                border.color: box.picked ? Theme.primary : Theme.outlineVariant
            }
            DashedFrame {
                visible: box.mirroring
                color: box.picked ? Theme.primary : Theme.tertiary
                radius: Look.radiusSmall
                line: Look.stroke.ring
            }
            Rectangle {
                visible: box.out?.main === true && box.modelData.enabled && !box.mirroring
                x: Look.space.sm
                y: Look.space.xs
                width: parent.width - 2 * Look.space.sm
                height: Look.space.xs
                radius: height / 2
                color: Theme.primary
            }
            Column {
                anchors.centerIn: parent
                width: parent.width - Look.space.md
                spacing: Look.space.xs
                visible: !box.mirroring

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Look.control.sm - Look.space.xs
                    height: width
                    radius: width / 2
                    color: box.picked ? Theme.primary : Theme.surface

                    Label {
                        anchors.centerIn: parent
                        role: "bodyStrong"
                        color: box.picked ? Theme.onPrimary : Theme.onSurface
                        text: box.out?.number ?? "?"
                    }
                }
                Label {
                    width: parent.width
                    visible: box.height > 2 * Look.control.lg && !box.mirroring
                    horizontalAlignment: Text.AlignHCenter
                    role: "label"
                    elide: Text.ElideRight
                    text: box.out ? (box.out.panel ? "Built-in" : box.out.model || box.modelData.output) : box.modelData.output
                }
                Label {
                    width: parent.width
                    visible: box.height > 2 * Look.control.lg
                    horizontalAlignment: Text.AlignHCenter
                    role: "caption"
                    color: box.mirroring ? Theme.tertiary : Theme.onSurfaceVariant
                    elide: Text.ElideRight
                    text: !box.modelData.enabled ? "Off" : box.mirroring ? "mirrors " + (Displays.output(box.modelData.mirror)?.number ?? "") : box.modelData.mode.width + "×" + box.modelData.mode.height + " · " + Math.round(box.modelData.mode.refresh) + " Hz" + (Math.abs(box.modelData.scale - 1) > 0.005 ? " · " + Math.round(box.modelData.scale * 100) + " %" : "")
                }
            }
            // A mirror sits inside the monitor it shows: only its number and a
            // copy glyph, in the corner, so the shown one's labels stay readable.
            Rectangle {
                visible: box.mirroring
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Look.space.xs
                width: mirrorRow.implicitWidth + Look.space.md
                height: Look.control.sm - Look.space.sm
                radius: height / 2
                color: box.picked ? Theme.primary : Theme.tertiaryContainer

                Row {
                    id: mirrorRow
                    anchors.centerIn: parent
                    spacing: Look.space.xs

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "content_copy"
                        size: Look.icon.sm
                        color: box.picked ? Theme.onPrimary : Theme.onTertiaryContainer
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "label"
                        color: box.picked ? Theme.onPrimary : Theme.onTertiaryContainer
                        text: box.out?.number ?? "?"
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: box.mirroring || !box.modelData.enabled ? Qt.PointingHandCursor : pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                preventStealing: true
                property point start
                onPressed: mouse => {
                    // A typed position goes to the monitor it was typed for first.
                    root.forceActiveFocus();
                    Displays.selected = box.modelData.output;
                    start = Qt.point(mouse.x, mouse.y);
                }
                onPositionChanged: mouse => {
                    if (!pressed || box.mirroring || !box.modelData.enabled)
                        return;
                    box.dx += mouse.x - start.x;
                    box.dy += mouse.y - start.y;
                }
                onReleased: {
                    if (box.dx !== 0 || box.dy !== 0)
                        Displays.drop(box.modelData.output, box.place.x + box.dx / root.k, box.place.y + box.dy / root.k);
                    box.dx = 0;
                    box.dy = 0;
                }
            }
        }
    }
}
