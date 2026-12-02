import QtQuick
import "../../../core"
import ".."

// A day's low-to-high bar on a scale shared by the days shown
// ("curve" and "columns" hours): the track in surfaceContainerHigh, the day's span from sky (cold)
// to yellow (warm). Set `width`.
//   low, high: the day's; min, max: the scale
Item {
    id: root

    property var low: null
    property var high: null
    property real min: 0
    property real max: 1

    readonly property real span: Math.max(1, max - min)
    readonly property bool known: typeof low === "number" && typeof high === "number"

    implicitHeight: WeatherLook.range

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.surfaceContainerHigh
    }
    Rectangle {
        visible: root.known
        x: root.known ? (root.low - root.min) / root.span * root.width : 0
        width: root.known ? Math.max(height, (root.high - root.low) / root.span * root.width) : 0
        height: parent.height
        radius: height / 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: Theme.sky
            }
            GradientStop {
                position: 1
                color: Theme.yellow
            }
        }
    }
}
