pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// One app's group in the caelestia look (Caelestia's notification group):
// the round picture with the app badge on the left; on the right
// the app's name, the newest entry's time and a count + chevron pill (red
// when critical), then one HistoryGroupLine per entry (the newest `few`;
// all when open). The pill or a right click opens or closes the group;
// hover lightens it.
//   group:    a cards.js group {key, app, site, n, count, items, critical}
//   open:     every entry shows
//   few:      entries shown while closed
//   openedId: the opened entry (-1 = none)
//   now:      wall clock in ms
//   toggled(), lineToggled(id)
Item {
    id: root

    required property var group
    property bool open: false
    property int few: 3
    property int openedId: -1
    property real now: Date.now()

    signal toggled
    signal lineToggled(int id)

    readonly property var _shown: open ? group.items : group.items.slice(0, few)
    readonly property color _fill: Theme.surface

    implicitHeight: Math.max(HistorySizes.picture, col.implicitHeight) + 2 * Look.space.md

    HoverHandler {
        id: hover
    }

    Surface {
        anchors.fill: parent
        radius: HistorySizes.groupRadius
        color: root._fill

        Rectangle {
            anchors.fill: parent
            radius: HistorySizes.groupRadius
            color: Theme.onSurface
            opacity: hover.hovered ? Look.stateLayer.hover / 2 : 0
            Behavior on opacity {
                SmallAnim {}
            }
        }
    }

    // Right click anywhere on the group opens or closes it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: root.toggled()
    }

    HistoryBadgedPicture {
        x: Look.space.md
        y: Look.space.md
        notification: root.group.n
        critical: root.group.critical
        ring: root._fill
    }

    ColumnLayout {
        id: col
        x: Look.space.md + HistorySizes.picture + Look.space.md
        y: Look.space.md
        width: parent.width - x - Look.space.md
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: HistorySizes.groupLine
            spacing: Look.space.sm

            Label {
                Layout.fillWidth: true
                role: "bodySmall"
                color: Theme.onSurfaceVariant
                elide: Text.ElideRight
                text: Notifications.appName(root.group.n)
            }
            Label {
                role: "bodySmall"
                tabular: true
                color: Theme.outline
                text: Notifications.ago(root.group.n.time, root.now)
            }
            // Count + chevron.
            ButtonBase {
                implicitWidth: pill.implicitWidth + Look.space.sm + Look.space.xs
                implicitHeight: HistorySizes.groupLine
                fill: root.group.critical ? Theme.error : Look.surfaceColor("high")
                contentColor: root.group.critical ? Theme.onError : Theme.onSurfaceVariant
                activeFocusOnTab: false
                Accessible.name: root.open ? "Show less" : "Show all"
                onClicked: root.toggled()

                Row {
                    id: pill
                    x: Look.space.sm
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "bodySmall"
                        tabular: true
                        color: root.group.critical ? Theme.onError : Theme.onSurfaceVariant
                        text: root.group.count
                    }
                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: root.open ? "expand_less" : "expand_more"
                        size: Look.icon.md
                        color: root.group.critical ? Theme.onError : Theme.onSurfaceVariant
                    }
                }
            }
        }

        Repeater {
            model: root._shown

            HistoryGroupLine {
                required property var modelData
                Layout.fillWidth: true
                notification: modelData
                opened: root.openedId === modelData.id
                now: root.now
                onToggled: root.lineToggled(modelData.id)
                onGroupToggled: root.toggled()
                onDismissed: Notifications.remove(modelData.id)
                onActionClicked: key => {
                    Notifications.invoke(modelData.id, key);
                    Notifications.close();
                }
            }
        }
    }
}
