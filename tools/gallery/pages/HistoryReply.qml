import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/notifications"
import "../shell/modules/notifications"

// Inline reply in the history drawer (PN3): the phone message opened in
// the stacks look (default) with its Reply chip, the stacks and caelestia
// looks with the field open and a draft typed.
Page {
    readonly property var history: [FakeNotifications.phoneMessage].concat(FakeStacks.history3.filter(n => [117, 112, 113].includes(n.id)))

    component Screen: Rectangle {
        width: Look.historyWidth + Look.barFillet + Look.space.xl
        height: 520
        color: Theme.surface
        clip: true
    }

    Row {
        spacing: Look.space.xl

        Screen {
            SideDrawer {
                anchors.fill: parent
                fullWidth: Look.historyWidth
                Component.onCompleted: _progress = 1

                // Before Reply: another notification's id is replied to.
                HistoryStacks {
                    anchors.fill: parent
                    framed: false
                    history: [Object.assign({}, FakeNotifications.phoneMessage, {
                            id: 141
                        })]
                    openedId: 141
                    serving: true
                }
            }
        }

        Screen {
            SideDrawer {
                anchors.fill: parent
                fullWidth: Look.historyWidth
                Component.onCompleted: _progress = 1

                HistoryStacks {
                    anchors.fill: parent
                    framed: false
                    history: Notifications.history
                    openedId: FakeNotifications.phoneMessage.id
                    serving: true
                }
            }
        }

        Screen {
            SideDrawer {
                anchors.fill: parent
                fullWidth: Look.historyWidth
                Component.onCompleted: _progress = 1

                HistoryCaelestia {
                    anchors.fill: parent
                    framed: false
                    history: Notifications.history
                    open: ({
                            "KDE Connect": true
                        })
                    openedId: FakeNotifications.phoneMessage.id
                    serving: true
                }
            }
        }
    }

    // The daemon's history reply, the panel open, and Reply clicked with a
    // draft typed.
    Component.onCompleted: {
        Notifications.history = history;
        Notifications.panelOpen = true;
        Notifications.replyDraft = "Yes! Bring it";
        Notifications.replyPlace = "history";
        Notifications.replyId = FakeNotifications.phoneMessage.id;
    }
    Component.onDestruction: {
        Notifications.endReply();
        Notifications.panelOpen = false;
        Notifications.history = [];
    }
}
