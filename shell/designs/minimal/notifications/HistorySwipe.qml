import QtQuick
import ".."

// The mouse of one history item (as Caelestia's): a left click
// clicks, a right click asks for the group, a middle click dismisses, a
// sideways drag past a third of the width slides it out and dismisses (less
// springs back). Its content (the default property) moves with the drag;
// buttons inside it keep their own clicks. Size it from its content.
//   swipe:     sideways drag dismisses (false: only clicks)
//   hovered:   (read) the pointer is over it, also over its buttons
//   clicked(), rightClicked(), dismissed()
Item {
    id: root

    property bool swipe: true
    readonly property bool hovered: hover.hovered
    default property alias content: body.data

    signal clicked
    signal rightClicked
    signal dismissed

    property bool _dragged: false

    HoverHandler {
        id: hover
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        drag.target: root.swipe ? body : null
        drag.axis: Drag.XAxis
        drag.minimumX: -root.width
        drag.maximumX: root.width
        onPressed: root._dragged = false
        onPositionChanged: {
            if (drag.active)
                root._dragged = true;
        }
        onReleased: {
            if (!root._dragged)
                return;
            if (Math.abs(body.x) > root.width / 3) {
                out.to = body.x > 0 ? root.width : -root.width;
                out.start();
            } else
                back.start();
        }
        onClicked: e => {
            if (root._dragged)
                return;
            if (e.button === Qt.MiddleButton)
                root.dismissed();
            else if (e.button === Qt.RightButton)
                root.rightClicked();
            else
                root.clicked();
        }
    }

    Item {
        id: body
        width: root.width
        height: root.height
        opacity: 1 - Math.min(0.6, Math.abs(x) / root.width)
    }

    SmallAnim {
        id: back
        target: body
        property: "x"
        to: 0
    }
    SmallAnim {
        id: out
        target: body
        property: "x"
        onFinished: root.dismissed()
    }
}
