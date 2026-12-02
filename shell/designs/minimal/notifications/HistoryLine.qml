pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// One notification inside an app card of the cards look. Closed:
// one line, the title, the body cut short, the time and a quiet ×. Opened
// (a click): the sender picture, the whole title and body, the time, and
// its actions as buttons (Open = the default action first). A click on an
// opened one closes it again; × deletes it either way.
//   notification: the notification object (protocol `history` entry)
//   opened:       shows the whole notification
//   indent:       left room of a closed line (under the card's app icon)
//   now:          wall clock in ms, for the times
//   toggled():    a click outside the buttons
//   closeClicked(), actionClicked(key)
Item {
    id: root

    required property var notification
    property bool opened: false
    property real indent: 0
    property real now: Date.now()

    signal toggled
    signal closeClicked
    signal actionClicked(string key)

    implicitHeight: opened ? full.implicitHeight + 2 * Look.space.sm : HistorySizes.lineHeight

    Rectangle {
        anchors.fill: parent
        radius: Look.radiusSmall
        color: Theme.onSurface
        opacity: mouse.containsMouse ? Look.stateLayer.hover : 0
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }

    // Closed: one line.
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: root.indent
        visible: !root.opened
        spacing: Look.space.sm

        Label {
            Layout.maximumWidth: parent.width * 0.45
            role: "bodyStrong"
            elide: Text.ElideRight
            text: root.notification.summary
        }
        Label {
            Layout.fillWidth: true
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            elide: Text.ElideRight
            text: (root.notification.body ?? "").replace(/\s+/g, " ")
        }
        Label {
            role: "caption"
            tabular: true
            color: Theme.outline
            text: Notifications.clock(root.notification.time, root.now)
        }
        CloseButton {}
    }

    // Opened: all of it.
    ColumnLayout {
        id: full
        x: 0
        y: Look.space.sm
        width: parent.width
        visible: root.opened
        spacing: Look.space.sm

        RowLayout {
            Layout.fillWidth: true
            spacing: Look.space.sm

            NotifAvatar {
                Layout.alignment: Qt.AlignTop
                notification: root.notification
                size: HistorySizes.openAvatar
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: 0

                Label {
                    Layout.fillWidth: true
                    role: "bodyStrong"
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    text: root.notification.summary
                }
                Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    role: "bodySmall"
                    color: Theme.onSurfaceVariant
                    wrapMode: Text.Wrap
                    maximumLineCount: 12
                    elide: Text.ElideRight
                    paragraph: true
                    text: root.notification.body ?? ""
                }
                Label {
                    Layout.topMargin: Look.space.xs
                    role: "caption"
                    tabular: true
                    color: Theme.outline
                    text: Notifications.clock(root.notification.time, root.now) + " · " + Notifications.ago(root.notification.time, root.now)
                }
            }
            CloseButton {
                Layout.alignment: Qt.AlignTop
            }
        }

        HistoryActionRow {
            Layout.fillWidth: true
            Layout.leftMargin: HistorySizes.openAvatar + Look.space.sm
            notification: root.notification
            look: "buttons"
            onActionClicked: key => root.actionClicked(key)
        }
    }

    component CloseButton: IconButton {
        size: "sm"
        kind: "plain"
        icon: "close"
        iconSize: Look.icon.sm
        contentColor: Theme.outline
        accessibleName: "Delete"
        activeFocusOnTab: false
        onClicked: root.closeClicked()
    }
}
