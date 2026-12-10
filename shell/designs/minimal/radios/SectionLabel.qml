import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../blocks"

// A popout section's label row ("Networks", "Paired"): the name, and at
// the end what the section is doing ("Scanning…") with a glyph that spins
// or pulses, or a button.
//   text, busyText; glyph ("" none), busy (spin or pulse it), spin
//   clicked(): the glyph as a button (not busy)
RowLayout {
    id: row

    property string text: ""
    property string busyText: ""
    property string glyph: ""
    property bool busy: false
    property bool spin: true
    signal clicked

    spacing: Look.space.sm
    implicitHeight: Look.control.sm

    Label {
        Layout.fillWidth: true
        Layout.leftMargin: Look.space.xs
        role: "label"
        color: Theme.onSurfaceVariant
        text: row.text
    }
    Label {
        visible: row.busy && row.busyText !== ""
        role: "caption"
        color: Theme.onSurfaceVariant
        text: row.busyText
    }
    Item {
        visible: row.glyph !== ""
        implicitWidth: Look.control.sm - Look.space.sm
        implicitHeight: implicitWidth
        Layout.rightMargin: Look.space.xs

        Icon {
            id: g
            anchors.centerIn: parent
            name: row.glyph
            size: Look.icon.sm
            filled: true
            color: row.busy ? Theme.primary : Theme.onSurfaceVariant

            RotationAnimation on rotation {
                running: row.busy && row.spin
                from: 0
                to: 360
                duration: 1000
                loops: Animation.Infinite
                onRunningChanged: if (!running)
                    g.rotation = 0
            }
            SequentialAnimation on opacity {
                running: row.busy && !row.spin
                loops: Animation.Infinite
                onRunningChanged: if (!running)
                    g.opacity = 1
                NumberAnimation {
                    to: 0.35
                    duration: 600
                }
                NumberAnimation {
                    to: 1
                    duration: 600
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            enabled: !row.busy
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }
    }
}
