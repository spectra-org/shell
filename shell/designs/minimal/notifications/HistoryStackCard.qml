pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// One notification card of the stacks look. Every card of a stack
// is this card, closed or fanned out: the same surface, padding and rows.
// The top card carries the app's header line (its icon, name, the time,
// "+N" while the rest is stacked behind; fanned out: Clear and a chevron
// that folds the stack); the cards under it show their time beside the
// title. A picture (screenshot, photo) shows large above the text, an
// avatar small beside it. Its actions (chips) and × show always (166 NA1:
// one tap away, no hover needed), or with `actions = "hover"` only on
// hover; hover lightens it. Opened: the whole body and its actions stay.
// Mouse (HistorySwipe): click, middle click or a sideways drag dismisses.
//   notification: the notification object
//   header:       the app's header line (the top card of a stack)
//   site:         a split browser stack's website picture (for the header)
//   more:         cards stacked behind it ("+N"; 0 = none)
//   fanned:       its stack is fanned out (the header shows Clear and fold)
//   opened:       the whole body and the actions show
//   now:          wall clock in ms
//   clicked(), dismissed(), actionClicked(key), foldClicked(), clearClicked()
Item {
    id: root

    required property var notification
    property bool header: true
    property string site: ""
    property int more: 0
    property bool fanned: false
    property bool opened: false
    property real now: Date.now()

    signal clicked
    signal dismissed
    signal actionClicked(string key)
    signal foldClicked
    signal clearClicked

    readonly property bool _always: Notifications.actionsAlways
    readonly property bool _actionsShown: (opened || _always || swipe.hovered) && actions.visible
    readonly property bool _avatar: (notification.image ?? "") !== "" && !picture.shown

    implicitHeight: col.implicitHeight + 2 * Look.space.md
    Behavior on implicitHeight {
        SmallAnim {}
    }

    HistorySwipe {
        id: swipe
        anchors.fill: parent
        onClicked: root.clicked()
        onDismissed: root.dismissed()

        Surface {
            anchors.fill: parent
            level: "high"
            radius: HistorySizes.stackRadius

            Rectangle {
                anchors.fill: parent
                radius: HistorySizes.stackRadius
                color: Theme.onSurface
                opacity: swipe.hovered ? Look.stateLayer.hover : 0
                Behavior on opacity {
                    SmallAnim {}
                }
            }
        }

        ColumnLayout {
            id: col
            x: Look.space.md
            y: Look.space.md
            width: parent.width - 2 * Look.space.md
            spacing: Look.space.sm

            // The app's header (top card).
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Look.icon.lg
                visible: root.header
                spacing: Look.space.sm

                HistoryAppIcon {
                    notification: root.notification
                    site: root.site
                    size: HistorySizes.stackIcon
                }
                Label {
                    Layout.fillWidth: true
                    role: "label"
                    color: Theme.onSurfaceVariant
                    elide: Text.ElideRight
                    text: Notifications.appName(root.notification)
                }
                Time {}
                // "+N": the cards stacked behind.
                Rectangle {
                    visible: root.more > 0 && !root.fanned
                    implicitWidth: Math.max(height, moreLabel.implicitWidth + 2 * Look.space.sm)
                    implicitHeight: HistorySizes.countHeight
                    radius: Look.radiusFull
                    color: Look.surfaceColor("highest")

                    Label {
                        id: moreLabel
                        anchors.centerIn: parent
                        role: "label"
                        tabular: true
                        text: "+" + root.more
                    }
                }
                SmallButton {
                    visible: root.fanned
                    icon: "clear_all"
                    accessibleName: "Clear " + Notifications.appName(root.notification)
                    onClicked: root.clearClicked()
                }
                SmallButton {
                    visible: root.fanned
                    icon: "expand_less"
                    accessibleName: "Show less"
                    onClicked: root.foldClicked()
                }
                CloseX {}
            }

            HistoryLargePicture {
                id: picture
                Layout.fillWidth: true
                notification: root.notification
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Look.space.md

                NotifAvatar {
                    Layout.alignment: Qt.AlignTop
                    visible: root._avatar
                    notification: root.notification
                    size: HistorySizes.picture
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 0

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Look.space.sm

                        Label {
                            Layout.fillWidth: true
                            role: "bodyStrong"
                            elide: Text.ElideRight
                            wrapMode: root.opened ? Text.Wrap : Text.NoWrap
                            maximumLineCount: root.opened ? 3 : 1
                            text: root.notification.summary
                        }
                        Time {
                            visible: !root.header
                        }
                        CloseX {
                            visible: !root.header && (root._always || swipe.hovered)
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: text !== ""
                        role: "body"
                        color: Theme.onSurfaceVariant
                        wrapMode: Text.Wrap
                        maximumLineCount: root.opened ? 12 : 2
                        elide: Text.ElideRight
                        paragraph: true
                        text: root.opened ? (root.notification.body ?? "") : (root.notification.body ?? "").replace(/\s+/g, " ")
                    }
                }
            }

            HistoryActionRow {
                id: actions
                Layout.fillWidth: true
                Layout.preferredHeight: root._actionsShown ? implicitHeight : 0
                opacity: root._actionsShown ? 1 : 0
                Behavior on opacity {
                    SmallAnim {}
                }
                clip: true
                notification: root.notification
                look: "chips"
                onActionClicked: key => root.actionClicked(key)
            }
        }
    }

    component Time: Label {
        role: "caption"
        tabular: true
        color: Theme.onSurfaceVariant
        text: Notifications.ago(root.notification.time, root.now)
    }

    component SmallButton: IconButton {
        size: "sm"
        kind: "tonal"
        Layout.preferredWidth: Look.icon.lg
        Layout.preferredHeight: Look.icon.lg
        fill: Look.surfaceColor("highest")
        contentColor: Theme.onSurface
        iconSize: Look.icon.sm
        activeFocusOnTab: false
    }

    // ×: deletes it (always, or on hover).
    component CloseX: SmallButton {
        visible: root._always || swipe.hovered
        icon: "close"
        accessibleName: "Delete"
        onClicked: root.dismissed()
    }
}
