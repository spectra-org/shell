pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../../core"
import "../../../modules/sharepicker"
import "../../../modules/sharepicker/picker.js" as P
import "../blocks"
import ".."

// SR1 (123): the region step on one screen. Drag a box, or click a window
// to take its box; the box stays on the screen it started on (xdph shares
// one output). Enter shares, Esc goes back to the sheet. The look follows
// the screenshot area picker (AreaPicker): the rest dimmed, a primary
// border. One per screen; the box lives in `host` so only one exists.
//   host: {output, box, keys (the screen with the keyboard), pick(output,
//   box), share(), back()}
PanelWindow {
    id: win

    required property var modelData
    required property var host

    readonly property string name: modelData?.name ?? ""
    readonly property bool mine: host.output === name && host.box !== null
    readonly property var box: mine ? host.box : null

    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "spectra-share-picker-region"
    WlrLayershell.keyboardFocus: host.keys === name ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: "transparent"

    // The windows on this screen's shown workspace, screen-local boxes, the
    // topmost (floating) first. Numbers only.
    function windowAt(px: real, py: real): var {
        const hits = [];
        for (const b of Picker.windowBoxes(win.name)) {
            const x = b.x - (win.modelData?.x ?? 0), y = b.y - (win.modelData?.y ?? 0);
            if (px >= x && px < x + b.w && py >= y && py < y + b.h)
                hits.push({
                    floating: b.floating,
                    box: P.region(x, y, x + b.w, y + b.h, win.width, win.height)
                });
        }
        hits.sort((a, b) => b.floating - a.floating);
        return hits.length > 0 ? hits[0].box : null;
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape)
                win.host.back();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                win.host.share();
            else
                return;
            event.accepted = true;
        }

        // The dim, with a hole for the box.
        Repeater {
            model: win.box === null ? [
                {
                    x: 0,
                    y: 0,
                    w: win.width,
                    h: win.height
                }
            ] : [
                {
                    x: 0,
                    y: 0,
                    w: win.width,
                    h: win.box.y
                },
                {
                    x: 0,
                    y: win.box.y + win.box.h,
                    w: win.width,
                    h: win.height - win.box.y - win.box.h
                },
                {
                    x: 0,
                    y: win.box.y,
                    w: win.box.x,
                    h: win.box.h
                },
                {
                    x: win.box.x + win.box.w,
                    y: win.box.y,
                    w: win.width - win.box.x - win.box.w,
                    h: win.box.h
                }
            ]
            Rectangle {
                required property var modelData
                x: modelData.x
                y: modelData.y
                width: modelData.w
                height: modelData.h
                color: Qt.alpha(Theme.secondaryContainer, 0.55)
            }
        }

        Rectangle {
            visible: win.box !== null
            x: win.box?.x ?? 0
            y: win.box?.y ?? 0
            width: win.box?.w ?? 0
            height: win.box?.h ?? 0
            color: "transparent"
            border.width: Look.stroke.ring
            border.color: Theme.primary
        }

        Chip {
            visible: win.box !== null
            x: Math.min(win.width - width, win.box?.x ?? 0)
            y: Math.min(win.height - height, (win.box?.y ?? 0) + (win.box?.h ?? 0) + Look.space.sm)
            text: win.box ? win.box.w + " × " + win.box.h + " at " + win.box.x + ", " + win.box.y + " · " + win.name : ""
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.CrossCursor
            property real sx: 0
            property real sy: 0
            property bool dragged: false
            onPressed: m => {
                sx = m.x;
                sy = m.y;
                dragged = false;
            }
            onPositionChanged: m => {
                if (!pressed)
                    return;
                if (Math.abs(m.x - sx) + Math.abs(m.y - sy) > Look.space.xs)
                    dragged = true;
                if (dragged)
                    win.host.pick(win.name, P.region(sx, sy, m.x, m.y, win.width, win.height));
            }
            onReleased: m => {
                if (!dragged)
                    win.host.pick(win.name, win.windowAt(m.x, m.y));
            }
        }

        RegionHint {
            visible: win.host.keys === win.name
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Look.space.xl
            canShare: win.host.box !== null
            onShared: win.host.share()
            onBack: win.host.back()
        }
    }
}
