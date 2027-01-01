import QtQuick
import ".."
import "../blocks"

// A level as a thick slider: its icon under it (column) or before it (row).
Slider {
    id: slider

    required property var entry

    orientation: entry.vertical ? Qt.Vertical : Qt.Horizontal
    interactive: true
    thickness: entry.vertical ? Look.osdTrack : Look.osdTrackRow
    width: entry.vertical ? implicitWidth : Look.osdSliderRowLength
    height: entry.vertical ? Look.osdSliderHeight : implicitHeight
    icon: entry.symbol
    accent: entry.accent
    value: entry.value
    onMoved: v => slider.entry.set(v)
    onStepped: dir => slider.entry.step(dir)
    iconInteractive: entry.toggles
    onIconClicked: slider.entry.toggle()
}
