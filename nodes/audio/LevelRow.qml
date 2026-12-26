import QtQuick
import QtQuick.Layouts
import Spectra.Design

// The mixer's mute button, slider (0..max shown as 0..1) and number.
Item {
    id: level

    property bool ready: false
    property real value: 0
    property real max: 1
    property bool muted: false
    property string icon: ""
    property string name: ""

    signal moved(real v)
    signal stepped(int dir)
    signal muteClicked

    implicitHeight: Look.control.sm + Look.space.sm + Look.space.xs

    TextMetrics {
        id: widest
        font: number.font
        text: "100%"
    }

    RowLayout {
        x: Look.space.xs
        width: parent.width - 2 * Look.space.xs
        y: Look.space.sm
        height: Look.control.sm
        spacing: Look.menuGap

        IconButton {
            size: "sm"
            icon: level.icon
            enabled: level.ready
            accessibleName: (level.muted ? "Unmute " : "Mute ") + level.name
            onClicked: level.muteClicked()
        }
        Slider {
            Layout.fillWidth: true
            orientation: Qt.Horizontal
            thickness: Look.space.lg
            interactive: level.ready
            value: level.max > 0 ? level.value / level.max : 0
            accent: level.muted ? Theme.outline : Theme.primary
            Accessible.role: Accessible.Slider
            Accessible.name: level.name + " volume"
            onMoved: v => level.moved(v * level.max)
            onStepped: dir => level.stepped(dir)
        }
        Label {
            id: number
            Layout.preferredWidth: widest.advanceWidth
            horizontalAlignment: Text.AlignRight
            role: "label"
            tabular: true
            color: Theme.onSurfaceVariant
            text: level.ready ? Math.round(level.value * 100) + "%" : "--"
        }
    }
}
