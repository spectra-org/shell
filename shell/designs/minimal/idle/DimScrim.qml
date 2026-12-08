import QtQuick
import ".."
import "../../../core"
import "../blocks"
import "../motion"

// What the idle dim draws (166 ID1): a scrim at half opacity, fading in,
// and with `hint` a pill at the bottom centre saying when the screens go
// off and what wakes them.
//   shown:       dimmed (the scrim fades in; off: gone at once)
//   hint:        the pill
//   secondsLeft: until screens off (-1: never or already due)
Item {
    id: root

    property bool shown: false
    property bool hint: true
    property int secondsLeft: -1

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: Theme.scrim
        // The window hides at once on wake, so the fade only shows coming in.
        opacity: root.shown ? 0.5 : 0
        Behavior on opacity {
            EnterAnim {}
        }
    }

    Rectangle {
        visible: root.shown && root.hint
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Look.space.xl
        height: Look.control.sm
        width: row.implicitWidth + Look.space.md + Look.space.lg
        radius: Look.radiusFull
        color: Theme.surfaceContainer

        Row {
            id: row
            x: Look.space.md
            anchors.verticalCenter: parent.verticalCenter
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "bedtime"
                size: Look.icon.sm
                color: Theme.onSurfaceVariant
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "body"
                tabular: true
                color: Theme.onSurfaceVariant
                text: root.secondsLeft > 0 ? "Screens off in " + root.secondsLeft + " s · move or type to wake" : "Dimmed · move or type to wake"
            }
        }
    }
}
