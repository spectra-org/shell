import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/notifications"

// The notification history open on the hero desk, one scene per look (the
// docs site, 147): the drawer out of the right edge, as HistoryPanel puts
// it; and the default look as a floating card (place "float").
Page {
    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: ["stacks", "caelestia", "cards", "timeline", "filters", "float"]

            SceneCase {
                id: c
                required property string modelData
                readonly property bool floats: modelData === "float"
                label: modelData

                SceneDesktop {
                    id: desk
                    dock: false

                    overlay: [
                        SideDrawer {
                            visible: !c.floats
                            x: desk.width - width
                            width: implicitWidth
                            height: desk.height
                            fullWidth: Look.historyWidth
                            Component.onCompleted: _progress = 1

                            History {
                                anchors.fill: parent
                                framed: false
                                look: c.modelData
                            }
                        },
                        // As HistoryPanel's window: the right edge, full height.
                        History {
                            visible: c.floats
                            x: desk.width - width
                            width: Look.historyWidth
                            height: desk.height
                            framed: true
                            look: "stacks"
                        }
                    ]
                }
            }
        }
    }

    component History: HistoryPanelContent {
        history: FakeStacks.history3
        serving: true
        dnd: false
    }
}
