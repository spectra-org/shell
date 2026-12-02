pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../../../modules/notifications/cards.js" as Cards
import "../blocks"

// The cards look of the history (a HistoryLook): a header
// (title and count, do not disturb, clear all), critical entries on top as
// critical cards, then one HistoryAppCard per app (newest first; the newest
// `openFirst` open). Mouse first: a click opens a card or an entry, its
// buttons act; × deletes, the card's Clear clears that app.
//   shown:     the panel is shown: resets the opened entry and scrolls to
//              the top when it turns true; the times tick only while true
//   opened:    {card key: bool} what the user opened or closed
//   all:       {card key: true} cards showing every entry
//   few, openFirst: entries per card before "Show more"; cards open at first
HistoryLook {
    id: panel

    property var opened: ({})
    property var all: ({})
    property int few: 3
    property int openFirst: 2

    readonly property var _cards: Cards.cards(history, n => Notifications.splits(n))

    onShowing: {
        flick.contentY = 0;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: panel.framed ? Look.spacing + Look.padding : Look.padding
        spacing: Look.spacing

        HistoryCardsHeader {
            Layout.fillWidth: true
            count: panel.history.length
            serving: panel.serving
            dnd: panel.dnd
        }

        HistoryEmpty {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: panel.history.length === 0
            serving: panel.serving
            dnd: panel.dnd
        }

        StyledFlickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: panel.history.length > 0
            clip: true
            contentWidth: width
            contentHeight: col.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            ColumnLayout {
                id: col
                width: flick.width
                spacing: Look.space.sm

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

                    HistoryAppCard {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        group: modelData
                        open: Cards.isOpen(panel.opened, modelData.key, index, panel.openFirst)
                        all: panel.all[modelData.key] === true
                        few: panel.few
                        openedId: panel.openedId
                        now: panel.now
                        onToggled: panel.opened = Cards.set(panel.opened, modelData.key, !open)
                        onAllToggled: panel.all = Cards.set(panel.all, modelData.key, !all)
                        onCleared: {
                            for (const id of Cards.ids(modelData))
                                Notifications.remove(id);
                        }
                        onLineToggled: id => panel.openedId = panel.openedId === id ? -1 : id
                    }
                }
            }
        }
    }
}
