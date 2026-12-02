import QtQuick
import ".."
import QtQuick.Layouts
import Quickshell
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// One notification in an app group of the caelestia look (after
// Caelestia's): closed, one line, the title bright and the body dim on the
// same line, cut off. A click opens it into a tinted block (critical:
// primaryContainer): the title wraps, the time on the right, the whole
// body, a row of equal-width tiles (× delete, its actions, copy). Mouse
// (HistorySwipe): a sideways drag or a middle click dismisses, a right
// click asks the group to open or close.
//   notification: the notification object
//   opened:       the block shows
//   now:          wall clock in ms
//   toggled(), groupToggled(), dismissed(), actionClicked(key)
Item {
    id: root

    required property var notification
    property bool opened: false
    property real now: Date.now()

    signal toggled
    signal groupToggled
    signal dismissed
    signal actionClicked(string key)

    readonly property bool _critical: notification.urgency === "critical"

    implicitHeight: opened ? block.implicitHeight + Look.space.sm + Look.space.md : HistorySizes.groupLine
    Behavior on implicitHeight {
        SmallAnim {}
    }

    HistorySwipe {
        id: swipe
        anchors.fill: parent
        anchors.leftMargin: -Look.space.sm
        anchors.rightMargin: -Look.space.sm
        onClicked: root.toggled()
        onRightClicked: root.groupToggled()
        onDismissed: root.dismissed()

        Rectangle {
            anchors.fill: parent
            radius: Look.radiusSmall
            color: root.opened ? (root._critical ? Theme.primaryContainer : Look.surfaceColor("high")) : Look.surfaceColor("high")
            opacity: root.opened ? 1 : swipe.hovered ? 1 : 0
            Behavior on opacity {
                SmallAnim {}
            }
        }

        // Closed: one line.
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Look.space.sm
            anchors.rightMargin: Look.space.sm
            visible: !root.opened
            spacing: Look.space.sm

            Label {
                Layout.maximumWidth: parent.width * 0.62
                role: "body"
                elide: Text.ElideRight
                text: root.notification.summary
            }
            Label {
                Layout.fillWidth: true
                role: "body"
                color: Theme.outline
                elide: Text.ElideRight
                text: (root.notification.body ?? "").replace(/\s+/g, " ")
            }
        }

        // Opened: the block.
        ColumnLayout {
            id: block
            x: Look.space.md
            y: Look.space.sm
            width: parent.width - 2 * Look.space.md
            visible: root.opened
            spacing: Look.space.sm

            RowLayout {
                Layout.fillWidth: true
                spacing: Look.space.sm

                Label {
                    Layout.fillWidth: true
                    role: "body"
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    text: root.notification.summary
                }
                Label {
                    Layout.alignment: Qt.AlignTop
                    role: "bodySmall"
                    tabular: true
                    color: Theme.outline
                    text: Notifications.clock(root.notification.time, root.now)
                }
            }
            Label {
                Layout.fillWidth: true
                visible: text !== ""
                role: "body"
                color: Theme.onSurfaceVariant
                wrapMode: Text.Wrap
                maximumLineCount: 12
                elide: Text.ElideRight
                paragraph: true
                text: root.notification.body ?? ""
            }
            HistoryActionRow {
                Layout.fillWidth: true
                notification: root.notification
                look: "tiles"
                onCloseClicked: root.dismissed()
                onActionClicked: key => root.actionClicked(key)
                onCopyClicked: Quickshell.clipboardText = [root.notification.summary, root.notification.body ?? ""].filter(s => s !== "").join("\n")
            }
        }
    }
}
