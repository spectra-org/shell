import QtQuick
import "../shell/core"

// A gallery page: a wallpaper-like backdrop (so floating surfaces, borders
// and shadows show) sized to its content plus a margin.
//   margin: room around the content
Rectangle {
    id: page

    property int margin: 32
    default property alias content: body.data

    implicitWidth: body.childrenRect.width + 2 * margin
    implicitHeight: body.childrenRect.height + 2 * margin
    gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop {
            position: 0
            color: Qt.darker(Theme.primaryContainer, 1.6)
        }
        GradientStop {
            position: 1
            color: Qt.darker(Theme.tertiaryContainer, 1.6)
        }
    }

    Item {
        id: body
        x: page.margin
        y: page.margin
        width: childrenRect.width
        height: childrenRect.height
    }
}
