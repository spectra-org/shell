import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/notifications"
import "../shell/designs/minimal/blocks"

// The caelestia look in the drawer at the mockup's size (860
// high): main, Vesktop open with Alex's message opened, empty, do not
// disturb with three.
Page {
    component Screen: Rectangle {
        width: Look.historyWidth + Look.barFillet + Look.space.xl
        color: Theme.surface
        clip: true
    }

    Row {
        spacing: Look.space.xl

        Repeater {
            model: [
                {
                    history: FakeStacks.history3,
                    open: {},
                    opened: -1,
                    dnd: false,
                    h: 860
                },
                {
                    history: FakeStacks.history3,
                    open: {
                        Vesktop: true
                    },
                    opened: 117,
                    dnd: false,
                    h: 860
                },
                {
                    history: [],
                    open: {},
                    opened: -1,
                    dnd: false,
                    h: 420
                },
                {
                    history: FakeStacks.history3.filter(n => [117, 112, 113].includes(n.id)),
                    open: {},
                    opened: -1,
                    dnd: true,
                    h: 420
                }
            ]

            Screen {
                id: screen
                required property var modelData
                height: modelData.h

                SideDrawer {
                    anchors.fill: parent
                    fullWidth: Look.historyWidth
                    Component.onCompleted: _progress = 1

                    HistoryCaelestia {
                        anchors.fill: parent
                        framed: false
                        history: screen.modelData.history
                        open: screen.modelData.open
                        openedId: screen.modelData.opened
                        dnd: screen.modelData.dnd
                        serving: true
                    }
                }
            }
        }
    }
}
