pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// One notification; critical ones are filled errorContainer.
// Header line (glyph, app · time, close), sender picture or app badge,
// summary and body, optional meta line, actions (first filled, rest tonal;
// critical: one action spans the card in onErrorContainer).
// No countdown line: popup deadlines live in the daemon (state.popups has none).
//   notification: the notification object (protocol `popups`/`history` entry)
//   now:          wall clock in ms, for the relative time
//   closable:     show the close button
//   selected:     primary ring (keyboard selection in the history)
//   showMeta:     show desktop entry · category
//   floating:     shadow (popups); off inside the history panel
//   compact:      the history's card: tighter padding, smaller body
//   bodyLines:    maximum body lines
//   pinned:       a pin glyph in the header line (kept on top in filters)
//   replyPlace:   where its reply field opens (Notifications.replyPlace):
//                 "history" or "popup:<screen>"
//   clicked():    click on the card outside the buttons
//   closeClicked(), actionClicked(key): close button, an action button
Item {
    id: root

    required property var notification
    property real now: Date.now()
    property bool closable: true
    property bool selected: false
    property bool showMeta: false
    property bool floating: true
    property bool compact: false
    property int bodyLines: 5
    property bool pinned: false
    property string replyPlace: "history"

    signal clicked
    signal closeClicked
    signal actionClicked(string key)

    // Inside the history panel (radiusLarge) the card is concentric.
    readonly property real _radius: compact ? Look.radiusInside(Look.radiusLarge) : Look.radiusNormal
    readonly property bool critical: notification.urgency === "critical"
    readonly property color _fg: critical ? Theme.onErrorContainer : Theme.onSurface
    readonly property color _fgVariant: critical ? Theme.onErrorContainer : Theme.onSurfaceVariant
    // A reply (PN3) is the first button; while open, the field replaces them.
    readonly property bool _replyable: Notifications.canReply(notification)
    readonly property bool _replying: _replyable && Notifications.replying(notification, replyPlace)
    readonly property var _buttons: {
        const a = notification.actions.filter(a => a.key !== "default");
        return _replyable ? a.filter(a => a.key === "inline-reply").concat(a.filter(a => a.key !== "inline-reply")) : a;
    }
    readonly property string _meta: [notification.desktop_entry, notification.category].filter(v => v).join(" · ")

    implicitWidth: Look.notifWidth
    implicitHeight: card.implicitHeight

    // Below the card: clicks the buttons don't take land here.
    MouseArea {
        anchors.fill: parent
        onClicked: root.clicked()
    }

    Card {
        id: card
        anchors.fill: parent
        floating: root.floating
        radius: root._radius
        color: root.critical ? Theme.errorContainer : Look.surfaceColor("normal")
        padding: root.compact ? Look.space.md : Look.padding
        spacing: root.compact ? Look.space.sm : Look.spacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Look.space.sm

            Icon {
                name: root.critical ? "priority_high" : "notifications"
                size: Look.icon.sm
                filled: true
                color: root.critical ? Theme.onErrorContainer : Theme.primary
                opacity: root.critical ? Look.notifCriticalQuiet : 1
            }
            Label {
                Layout.fillWidth: true
                role: "bodySmall"
                color: root._fgVariant
                opacity: root.critical ? Look.notifCriticalQuiet : 1
                elide: Text.ElideRight
                text: [root.critical ? "Urgent" : "", root.notification.origin ?? "", root.notification.app, Notifications.ago(root.notification.time, root.now)].filter(v => v).join(" · ")
            }
            Icon {
                visible: root.pinned
                name: "push_pin"
                size: Look.icon.sm
                color: root._fgVariant
                opacity: root.critical ? Look.notifCriticalQuiet : 1
            }
            IconButton {
                visible: root.closable
                Layout.preferredWidth: Look.notifCloseSize
                Layout.preferredHeight: Look.notifCloseSize
                kind: "plain"
                icon: "close"
                // onErrorContainer on the critical fill.
                contentColor: root._fgVariant
                iconSize: Look.icon.sm
                accessibleName: "Dismiss"
                activeFocusOnTab: false
                onClicked: root.closeClicked()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Look.space.md

            NotifAvatar {
                // Critical: the badge sits centred beside the text.
                Layout.alignment: root.critical ? Qt.AlignVCenter : Qt.AlignTop
                notification: root.notification
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: root.critical ? Qt.AlignVCenter : Qt.AlignTop
                spacing: 0

                Label {
                    Layout.fillWidth: true
                    role: root.critical ? "headline" : "title"
                    color: root._fg
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    text: root.notification.summary
                }
                Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    role: root.compact ? "bodySmall" : "body"
                    color: root._fgVariant
                    opacity: root.critical ? Look.notifCriticalBody : 1
                    wrapMode: Text.Wrap
                    maximumLineCount: root.bodyLines
                    elide: Text.ElideRight
                    paragraph: true
                    text: root.notification.body
                }
                Label {
                    Layout.fillWidth: true
                    Layout.topMargin: Look.space.xs
                    visible: root.showMeta && text !== ""
                    role: "caption"
                    color: root.critical ? Theme.onErrorContainer : Theme.outline
                    elide: Text.ElideRight
                    text: root._meta
                }
            }
        }

        Flow {
            id: actions
            Layout.fillWidth: true
            visible: root._buttons.length > 0 && !root._replying
            spacing: Look.space.sm

            Repeater {
                model: root._buttons

                Button {
                    required property var modelData
                    required property int index
                    // Critical: a single action spans the card.
                    readonly property bool _wide: root.critical && root._buttons.length === 1
                    width: _wide ? actions.width : implicitWidth
                    size: "sm"
                    kind: index === 0 ? "filled" : "tonal"
                    // Critical: the main action in onErrorContainer on the red fill.
                    fill: root.critical && index === 0 ? Theme.onErrorContainer : (kind === "tonal" ? Theme.secondaryContainer : Theme.primary)
                    contentColor: root.critical && index === 0 ? Theme.errorContainer : (kind === "tonal" ? Theme.onSecondaryContainer : Theme.onPrimary)
                    readonly property bool _reply: root._replyable && modelData.key === "inline-reply"
                    icon: _reply ? "reply" : ""
                    text: modelData.label
                    activeFocusOnTab: false
                    onClicked: {
                        if (_reply)
                            Notifications.startReply(root.notification.id, root.replyPlace);
                        else
                            root.actionClicked(modelData.key);
                    }
                }
            }
        }

        Loader {
            Layout.fillWidth: true
            active: root._replying
            visible: active
            sourceComponent: NotifReply {
                notification: root.notification
                fill: root.critical ? Theme.surfaceContainerHigh : Look.surfaceColor("high")
            }
        }
    }

    SelectionRing {
        radius: root._radius
        shown: root.selected
    }
}
