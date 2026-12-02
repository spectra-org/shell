pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// One app's card in the cards look: the app's icon and
// name (a split browser: the site's picture, the browser's name quiet), the
// count, the newest entry's time, Clear (the whole card) and a chevron. A
// click on the header opens or closes it; open, it lists the newest `few`
// entries as HistoryLines (a click opens one) and "Show N more".
//   group:   a cards.js group {key, app, site, n, count, items}
//   open:    the entries show
//   all:     every entry shows, not just `few`
//   few:     entries shown before "Show more"
//   openedId: the id of the opened entry (-1 = none)
//   now:     wall clock in ms
//   toggled(), allToggled(), cleared(), lineToggled(id)
Item {
    id: root

    required property var group
    property bool open: true
    property bool all: false
    property int few: 3
    property int openedId: -1
    property real now: Date.now()

    signal toggled
    signal allToggled
    signal cleared
    signal lineToggled(int id)

    readonly property var _shown: all ? group.items : group.items.slice(0, few)
    readonly property real _indent: HistorySizes.cardIcon + Look.space.sm

    implicitHeight: col.implicitHeight + 2 * Look.space.sm

    // The style's card (outlined: a border, as the other looks' rows).
    Surface {
        anchors.fill: parent
        radius: HistorySizes.cardRadius
        level: "high"
    }

    ColumnLayout {
        id: col
        x: Look.space.md
        y: Look.space.sm
        width: parent.width - 2 * Look.space.md
        spacing: 0

        Item {
            Layout.fillWidth: true
            implicitHeight: Look.control.md

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggled()
            }
            RowLayout {
                anchors.fill: parent
                spacing: Look.space.sm

                HistoryAppIcon {
                    notification: root.group.n
                    site: root.group.site
                    size: HistorySizes.cardIcon
                }
                Label {
                    Layout.fillWidth: true
                    role: "bodyStrong"
                    elide: Text.ElideRight
                    text: Notifications.appName(root.group.n)
                }
                Rectangle {
                    implicitWidth: Math.max(height, count.implicitWidth + 2 * Look.space.sm)
                    implicitHeight: HistorySizes.countHeight
                    radius: Look.radiusFull
                    color: Look.surfaceColor("highest")

                    Label {
                        id: count
                        anchors.centerIn: parent
                        role: "caption"
                        tabular: true
                        text: root.group.count
                    }
                }
                Label {
                    role: "caption"
                    tabular: true
                    color: Theme.onSurfaceVariant
                    text: Notifications.ago(root.group.n.time, root.now)
                }
                IconButton {
                    size: "sm"
                    kind: "plain"
                    icon: "clear_all"
                    iconSize: Look.icon.md
                    accessibleName: "Clear " + Notifications.appName(root.group.n)
                    activeFocusOnTab: false
                    onClicked: root.cleared()
                }
                Icon {
                    name: "expand_more"
                    size: Look.icon.md
                    color: Theme.onSurfaceVariant
                    rotation: root.open ? 180 : 0
                    Behavior on rotation {
                        SmallAnim {}
                    }
                }
            }
        }

        // Entries: slide open.
        Item {
            Layout.fillWidth: true
            implicitHeight: root.open ? lines.implicitHeight : 0
            clip: true
            Behavior on implicitHeight {
                LargeAnim {}
            }

            ColumnLayout {
                id: lines
                width: parent.width
                spacing: 0

                Repeater {
                    model: root.open || lines.height > 0 ? root._shown : []

                    HistoryLine {
                        required property var modelData
                        Layout.fillWidth: true
                        notification: modelData
                        opened: root.openedId === modelData.id
                        indent: root._indent
                        now: root.now
                        onToggled: root.lineToggled(modelData.id)
                        onCloseClicked: Notifications.remove(modelData.id)
                        onActionClicked: key => {
                            Notifications.invoke(modelData.id, key);
                            Notifications.close();
                        }
                    }
                }
                Button {
                    Layout.leftMargin: root._indent - Look.space.md
                    visible: root.group.count > root.few
                    size: "sm"
                    fill: "transparent"
                    contentColor: Theme.primary
                    text: root.all ? "Show less" : "Show " + (root.group.count - root.few) + " more"
                    activeFocusOnTab: false
                    onClicked: root.allToggled()
                }
            }
        }
    }
}
