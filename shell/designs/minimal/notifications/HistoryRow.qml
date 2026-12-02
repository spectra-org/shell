pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// A compact history entry: picture, title, one line of body.
// "row" (the timeline look, an open group's older entries): a radiusSmall
// square picture, the clock time at the end, tight padding. "card"
// (the filters look): a round picture, roomier, no time.
//   notification: the notification object (protocol `history` entry)
//   now:          wall clock in ms, for the time
//   selected:     keyboard selection ring
//   variant:      "row" | "card"
//   clicked():    click anywhere on it
Item {
    id: root

    required property var notification
    property real now: Date.now()
    property bool selected: false
    property string variant: "row"

    signal clicked

    readonly property bool _card: variant === "card"
    readonly property int _pad: _card ? Look.space.md : Look.space.sm

    implicitHeight: row.implicitHeight + 2 * _pad

    Surface {
        anchors.fill: parent
        radius: HistorySizes.itemRadius
    }
    Rectangle {
        anchors.fill: parent
        radius: HistorySizes.itemRadius
        color: Theme.onSurface
        opacity: mouse.containsMouse ? Look.stateLayer.hover : 0
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.margins: root._pad
        spacing: root._card ? Look.space.md : Look.space.sm

        NotifAvatar {
            notification: root.notification
            size: HistorySizes.avatar
            radius: root._card ? Look.radiusFull : Look.radiusSmall
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: Look.space.sm

                Label {
                    Layout.fillWidth: true
                    role: "bodyStrong"
                    elide: Text.ElideRight
                    text: root.notification.summary
                }
                Label {
                    visible: !root._card
                    role: "caption"
                    tabular: true
                    color: Theme.outline
                    text: Notifications.clock(root.notification.time, root.now)
                }
            }
            Label {
                Layout.fillWidth: true
                visible: text !== ""
                role: "bodySmall"
                color: Theme.onSurfaceVariant
                elide: Text.ElideRight
                maximumLineCount: 1
                text: root.notification.body.replace(/\s+/g, " ")
            }
        }
    }

    SelectionRing {
        radius: HistorySizes.itemRadius
        shown: root.selected
    }
}
