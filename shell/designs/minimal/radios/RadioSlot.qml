import QtQuick
import ".."
import "../../../core"
import "../blocks"

// One glyph of the status pill (or a `wifi` / `bluetooth` entry on its
// own): a slot that opens its popout on hover and pins it on a click;
// ringed while its popout is open. The connecting glyph pulses.
//   kind:    the popout ("wifi" | "bluetooth")
//   glyph, tone ("status" | "limited" | "idle" | "quiet"), pulse
//   popouts: the bar's BarPopoutState (null: none, e.g. the gallery)
//   label:   the accessible name
Item {
    id: root

    property string kind: ""
    property string glyph: ""
    property string tone: "status"
    property bool pulse: false
    property var popouts: null
    property string label: ""
    readonly property bool open: popouts !== null && popouts.shown && popouts.key === kind

    implicitWidth: Look.barWsSlot
    implicitHeight: Look.barWsSlot

    function centre(): real {
        return root.mapToItem(null, 0, root.height / 2).y;
    }
    function pin(): void {
        if (root.popouts !== null)
            root.popouts.pin(root.kind, root.kind, null, root.centre());
    }

    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: pin()

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (root.popouts === null)
                return;
            if (hovered)
                root.popouts.hover(root.kind, root.kind, null, root.centre());
            else
                root.popouts.unhover(root.kind);
        }
    }
    Component.onDestruction: {
        if (hover.hovered && root.popouts !== null)
            root.popouts.unhover(root.kind);
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.pin()
    }

    Rectangle {
        anchors.fill: parent
        radius: Look.radiusFull
        color: Qt.alpha(Theme.onSurface, Look.stateLayer.hover)
        border.width: Look.stroke.ring
        border.color: Theme.primary
        visible: root.open
    }

    Icon {
        id: icon
        anchors.centerIn: parent
        name: root.glyph
        size: Look.barIconSize
        filled: true
        color: root.tone === "limited" ? Theme.yellow : root.tone === "quiet" ? Theme.outline : root.tone === "idle" ? Look.barIconColor : Look.barStatusColor

        SequentialAnimation on opacity {
            running: root.pulse
            loops: Animation.Infinite
            onRunningChanged: if (!running)
                icon.opacity = 1
            NumberAnimation {
                to: 0.35
                duration: 600
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                to: 1
                duration: 600
                easing.type: Easing.InOutSine
            }
        }
    }
}
