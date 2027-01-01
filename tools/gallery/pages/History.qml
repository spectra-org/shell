import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/notifications"
import "../shell/designs/minimal/blocks"

// The older history looks in the drawer, each in a fake screen (stacks and
// caelestia: own pages). Top: the cards look: as opened,
// with an entry opened and a card showing all, empty with do not disturb
// on. Middle: the timeline and filters looks (do not disturb
// on). Below: the float place (stacks, cards), and the timeline searching.
Page {
    component Screen: Rectangle {
        width: Look.historyWidth + Look.barFillet + Look.space.xl
        height: 660
        color: Theme.surface
        clip: true
    }

    Column {
        spacing: Look.space.xl

        Row {
            spacing: Look.space.xl

            Repeater {
                model: [
                    {
                        history: FakeHistory.history,
                        opened: -1,
                        all: {},
                        dnd: false
                    },
                    {
                        history: FakeHistory.history,
                        opened: 20,
                        all: {
                            Vesktop: true
                        },
                        dnd: false
                    },
                    {
                        history: [],
                        opened: -1,
                        all: {},
                        dnd: true
                    }
                ]

                Screen {
                    id: cardScreen
                    required property var modelData

                    SideDrawer {
                        anchors.fill: parent
                        fullWidth: Look.historyWidth
                        Component.onCompleted: _progress = 1

                        HistoryCards {
                            anchors.fill: parent
                            framed: false
                            history: cardScreen.modelData.history
                            openedId: cardScreen.modelData.opened
                            all: cardScreen.modelData.all
                            dnd: cardScreen.modelData.dnd
                            serving: true
                        }
                    }
                }
            }
        }

        Row {
            spacing: Look.space.xl

            Repeater {
                model: [
                    {
                        look: "timeline",
                        dnd: false
                    },
                    {
                        look: "filters",
                        dnd: true
                    }
                ]

                Screen {
                    id: screen
                    required property var modelData

                    SideDrawer {
                        anchors.fill: parent
                        fullWidth: Look.historyWidth
                        Component.onCompleted: _progress = 1

                        HistoryPanelContent {
                            anchors.fill: parent
                            framed: false
                            look: screen.modelData.look
                            dnd: screen.modelData.dnd
                            history: FakeHistory.history
                            serving: true
                        }
                    }
                }
            }
        }

        Row {
            spacing: Look.space.xl

            HistoryPanelContent {
                width: Look.historyWidth
                height: 440
                look: "cards"
                history: FakeHistory.history
                serving: true
                dnd: false
            }

            HistoryPanelContent {
                width: Look.historyWidth
                height: 440
                look: "stacks"
                history: FakeStacks.history3
                serving: true
                dnd: false
            }

            HistoryPanelContent {
                width: Look.historyWidth
                height: 440
                look: "timeline"
                query: "al"
                history: FakeHistory.history
                serving: true
                dnd: false
            }
        }
    }
}
