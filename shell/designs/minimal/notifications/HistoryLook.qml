import QtQuick
import ".."
import "../../../modules/notifications"
import "../blocks"

// What the mouse-first history looks share (stacks, caelestia, cards; each
// adds its content): the panel's inputs, a `now` that ticks while shown,
// Esc (close) and Ctrl+Delete or Shift+Delete (clear all), and the frame.
// Turning shown resets `now` and `openedId`, emits showing() (the look
// resets its own state there and scrolls to the top), then takes the keys.
//   history, serving, dnd: as HistoryPanelContent
//   framed:     its own floating surface (place = "float") at `frameLevel`
//   openedId:   the opened entry (-1 = none)
Item {
    id: panel

    property var history: Notifications.history
    property bool serving: Notifications.serving
    property bool dnd: Notifications.dnd
    property bool framed: true
    property bool shown: false
    property int openedId: -1
    property real now: Date.now()
    property string frameLevel: "low"

    signal showing

    onShownChanged: {
        if (shown) {
            now = Date.now();
            openedId = -1;
            showing();
            keys.forceActiveFocus();
        }
    }

    // A closed reply field leaves the keys to Esc and clear again.
    Connections {
        target: Notifications
        function onReplyEnded() {
            if (panel.shown)
                keys.forceActiveFocus();
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: panel.shown
        onTriggered: panel.now = Date.now()
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape)
                Notifications.close();
            else if (event.key === Qt.Key_Delete && (event.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
                Notifications.clear();
            else
                return;
            event.accepted = true;
        }
    }

    Surface {
        anchors.fill: parent
        anchors.margins: Look.spacing
        visible: panel.framed
        level: panel.frameLevel
        radius: Look.radiusLarge
        floating: true
    }
}
