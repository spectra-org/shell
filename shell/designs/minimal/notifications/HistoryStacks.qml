pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/media"
import "../../../modules/notifications"
import "../../../modules/notifications/cards.js" as Cards
import "../blocks"

// The stacks look of the history (the default; a HistoryLook): a header (title
// and count, do not disturb, Clear all), a quiet banner while do not
// disturb is on, the playing media as a media card (cover, seek, controls;
// the player app's own notifications fold into it), critical entries as
// critical cards, then one HistoryStack per app (newest first): its newest
// entry as a big card with the rest stacked behind, fanned out on a click.
// Mouse first: a click fans a stack out or opens a card; hover shows a
// card's × and actions; a middle click or a sideways drag dismisses.
//   shown:    the panel is shown: folds the stacks, scrolls to the top
//   player:   the media card's MPRIS player (default Media.active; null:
//             no card)
//   fanned:   {group key: true} fanned-out stacks
HistoryLook {
    id: panel

    property var player: Media.enabled && Media.info.hidden !== true ? Media.active : null
    property var fanned: ({})

    // What the stacks show: the player's own entries fold into the media
    // card, so the count and the empty state go by this, not by history.
    readonly property var _shown: history.filter(n => !Notifications.fromPlayer(n, player))
    readonly property var _cards: Cards.cards(_shown, n => Notifications.splits(n))

    onShowing: {
        fanned = {};
        flick.contentY = 0;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: panel.framed ? Look.spacing + Look.padding : Look.padding
        spacing: Look.spacing

        HistoryCardsHeader {
            Layout.fillWidth: true
            look: "stacks"
            count: panel._shown.length
            serving: panel.serving
            dnd: panel.dnd
        }

        // Do not disturb: a quiet banner.
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Look.control.md
            visible: panel.dnd && panel._shown.length > 0
            radius: Look.radiusNormal
            color: Theme.primaryContainer

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Look.space.md
                anchors.rightMargin: Look.space.md
                spacing: Look.space.sm

                Icon {
                    name: "do_not_disturb_on"
                    filled: true
                    size: Look.icon.md
                    color: Theme.yellow
                }
                Label {
                    Layout.fillWidth: true
                    role: "bodySmall"
                    color: Theme.onPrimaryContainer
                    elide: Text.ElideRight
                    text: "Popups are paused; critical ones still show."
                }
            }
        }

        // The playing media.
        Surface {
            Layout.fillWidth: true
            Layout.preferredHeight: media.implicitHeight + 2 * Look.space.md
            visible: panel.player !== null
            level: "high"
            radius: HistorySizes.stackRadius

            MediaCard {
                id: media
                x: Look.space.md
                y: Look.space.md
                width: parent.width - 2 * Look.space.md
                player: panel.player
                switcher: "none"
                coverSize: HistorySizes.mediaCover
                ownExtras: false
            }
        }

        HistoryEmpty {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: panel._shown.length === 0
            serving: panel.serving
            dnd: panel.dnd
        }

        StyledFlickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: panel._shown.length > 0
            clip: true
            contentWidth: width
            contentHeight: col.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            ColumnLayout {
                id: col
                width: flick.width
                spacing: Look.space.md

                Repeater {
                    model: panel._cards.critical

                    NotificationCard {
                        required property var modelData
                        Layout.fillWidth: true
                        notification: modelData
                        now: panel.now
                        closable: true
                        floating: false
                        compact: true
                        bodyLines: 3
                        onCloseClicked: Notifications.remove(modelData.id)
                        onActionClicked: key => {
                            Notifications.invoke(modelData.id, key);
                            Notifications.close();
                        }
                    }
                }

                Repeater {
                    model: panel._cards.groups

                    HistoryStack {
                        required property var modelData
                        Layout.fillWidth: true
                        group: modelData
                        fanned: panel.fanned[modelData.key] === true
                        openedId: panel.openedId
                        now: panel.now
                        onFanToggled: panel.fanned = Cards.set(panel.fanned, modelData.key, !fanned)
                        onOpened: id => panel.openedId = panel.openedId === id ? -1 : id
                        onCleared: {
                            for (const id of Cards.ids(modelData))
                                Notifications.remove(id);
                        }
                    }
                }
            }
        }
    }
}
