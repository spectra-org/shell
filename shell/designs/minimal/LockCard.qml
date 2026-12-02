import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "../../core"
import "blocks"

// A lock entry card: one width for every card, a quiet header
// (glyph and label) and the entry's content below. The design decides what
// each entry shows per privacy level; this is only the frame.
//   icon, label: the header
//   backdrop: items under the content, clipped to the card's corners
//             (e.g. the weather card's light)
Surface {
    id: card

    property string icon: ""
    property string label: ""
    // Nothing to show: the entry leaves no gap (LockView).
    property bool empty: false
    default property alias content: body.data
    property alias backdrop: back.data

    implicitWidth: Look.lockCardWidth
    implicitHeight: column.implicitHeight + 2 * Look.padding
    level: "high"
    radius: Look.radiusLarge
    floating: true

    ClippingRectangle {
        id: back
        anchors.fill: parent
        radius: card.radius
        color: "transparent"
    }

    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: Look.padding
        spacing: Look.space.sm

        RowLayout {
            spacing: Look.space.sm

            Icon {
                name: card.icon
                size: Look.icon.sm
                filled: true
                color: Theme.onSurfaceVariant
            }
            Label {
                Layout.fillWidth: true
                role: "label"
                color: Theme.onSurfaceVariant
                text: card.label
            }
        }

        ColumnLayout {
            id: body
            Layout.fillWidth: true
            spacing: Look.space.sm
        }
    }
}
