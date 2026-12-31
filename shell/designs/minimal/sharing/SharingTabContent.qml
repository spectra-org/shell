import QtQuick
import "../../../core"
import "../../../modules/power"
import ".."
import "../blocks"

// The share tab itself: errorContainer, joined to the top edge with
// fillets like a top launcher drawer, a pulsing dot and "Sharing this
// screen" (the shared monitor) or "Sharing DP-1" (another one). SharingTab
// is the window around it; it is Look.sharingTabFillet wider on each side.
//   label: the text
//   pulse: the dot pulses
Item {
    id: root

    property string label: "Sharing"
    property bool pulse: true

    implicitWidth: row.implicitWidth + 2 * Look.space.md + 2 * Look.sharingTabFillet
    implicitHeight: Look.sharingTab

    JoinedShape {
        width: root.width
        height: root.height
        bx: Look.sharingTabFillet
        by: 0
        bw: root.width - 2 * Look.sharingTabFillet
        bh: root.height
        radius: Look.sharingTabFillet
        fillet: Look.sharingTabFillet
        color: Theme.errorContainer
        tl: "left"
        tr: "right"
        br: "round"
        bl: "round"
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Look.space.sm

        Rectangle {
            id: pulseDot
            anchors.verticalCenter: parent.verticalCenter
            width: Look.sharingDot
            height: Look.sharingDot
            radius: Look.radiusFull
            color: Theme.error

            SequentialAnimation on opacity {
                running: root.pulse && root.visible && !Battery.batteryMode
                loops: Animation.Infinite
                // Held still in battery mode: back to fully shown.
                onRunningChanged: if (!running)
                    pulseDot.opacity = 1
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
        Label {
            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            color: Theme.onErrorContainer
            text: root.label
        }
    }
}
