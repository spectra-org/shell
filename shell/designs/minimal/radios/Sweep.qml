import QtQuick
import ".."
import "../../../core"

// A thin indeterminate line: something is under way (a scan, a connection).
Rectangle {
    id: root

    property bool running: visible

    implicitHeight: 3
    radius: Look.radiusFull
    color: Theme.surfaceContainerHighest
    clip: true

    Rectangle {
        id: bar
        width: root.width * 0.3
        height: root.height
        radius: Look.radiusFull
        color: Theme.primary

        NumberAnimation on x {
            running: root.running && root.width > 0
            from: -bar.width
            to: root.width
            duration: 1400
            loops: Animation.Infinite
        }
    }
}
