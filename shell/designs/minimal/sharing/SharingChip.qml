import QtQuick
import "../../../core"
import "../../../modules/power"
import "../../../modules/sharing"
import ".."
import "../blocks"

// The share chip in the bar. A bar pill in errorContainer, the
// screen_share glyph in error red and a slowly pulsing dot, yellow while
// something is shown during the share (PB1). Hover or a click opens the
// share card (SharingCard) in the bar's popout; a right-click pins it; the
// sharePrivacy key pins it with the keyboard (BarPopoutState.keyOpen). In
// the modes entry it takes the plain sharing glyph's place; a bar without
// modes gets it at its end (BarContent).
//   popouts: the bar's BarPopoutState (null: no card, e.g. the gallery)
//   pulse:   the dot pulses (the gallery stops it for a steady picture)
//   shown:   something is shown during the share (default: live)
Item {
    id: root

    property var popouts: null
    property bool pulse: true
    property bool shown: Sharing.privacy.shown ?? false

    implicitWidth: Look.sharingChip
    implicitHeight: Look.sharingChip

    function centre(): real {
        return root.mapToItem(null, 0, root.height / 2).y;
    }

    Accessible.role: Accessible.Button
    Accessible.name: root.shown ? "Sharing the screen, something is shown" : "Sharing the screen"
    Accessible.onPressAction: pinned()

    function pinned(): void {
        if (root.popouts !== null)
            root.popouts.pin("sharing", "sharing", null, root.centre());
    }

    Connections {
        target: root.popouts
        function onKeyOpen(kind: string) {
            if (kind === "sharing" && root.visible)
                root.popouts.pin("sharing", "sharing", {
                    keys: true
                }, root.centre());
        }
    }

    HoverHandler {
        onHoveredChanged: {
            if (root.popouts === null)
                return;
            if (hovered)
                root.popouts.hover("sharing", "sharing", null, root.centre());
            else
                root.popouts.unhover("sharing");
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.pinned()
    }

    Rectangle {
        anchors.centerIn: parent
        width: Look.sharingChip
        height: Look.sharingChip
        radius: Look.radiusFull
        color: Theme.errorContainer

        Icon {
            anchors.centerIn: parent
            name: "screen_share"
            size: Look.barIconSize
            color: Theme.error
        }

        Rectangle {
            id: dot
            // On the circle at the top right (45 degrees).
            x: parent.width / 2 + parent.width * Math.SQRT1_2 / 2 - width / 2
            y: parent.height / 2 - parent.height * Math.SQRT1_2 / 2 - height / 2
            width: Look.sharingDot
            height: Look.sharingDot
            radius: Look.radiusFull
            color: root.shown ? Theme.yellow : Theme.error
            border.width: Look.stroke.ring
            border.color: Look.surfaceColor(Look.barLevel)

            SequentialAnimation on opacity {
                running: root.pulse && root.visible && !Battery.batteryMode
                loops: Animation.Infinite
                // Held still in battery mode: back to fully shown.
                onRunningChanged: if (!running)
                    dot.opacity = 1
                NumberAnimation {
                    to: Look.stateLayer.disabled
                    duration: Look.sharingPulse / 2
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 1
                    duration: Look.sharingPulse / 2
                    easing.type: Easing.InOutSine
                }
            }
        }
    }
}
