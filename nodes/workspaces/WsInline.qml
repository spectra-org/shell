import QtQuick
import Spectra.Design
import Spectra.Design.Minimal

// [bar.workspaces.special] place = "inline": a line, then the special
// workspaces inside the pill; grows and fades in and out (its gap to the
// slots is inside it, so nothing jumps).
Item {
    id: root

    // The WorkspacesBar it draws for.
    required property Item bar
    readonly property bool shown: bar.place === "inline" && bar.reveal

    visible: height > 0
    width: Look.barWsSlot
    height: shown ? inlineColumn.implicitHeight : 0
    opacity: shown ? 1 : 0
    clip: true

    Behavior on height {
        SmallAnim {}
    }
    Behavior on opacity {
        SmallAnim {}
    }

    Column {
        id: inlineColumn
        width: parent.width
        topPadding: Look.barWsGap
        spacing: Look.barWsGap

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Look.barWsDivider
            height: Look.stroke.hairline
            color: Theme.outline
        }

        WsSpecials {
            bar: root.bar
        }
    }
}
