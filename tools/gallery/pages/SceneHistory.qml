import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/notifications"

// The notification history open on the hero desk, one scene per look (the
// docs site, 147): the drawer out of the right edge, as HistoryPanel puts it.
Page {
    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: ["stacks", "caelestia", "cards", "timeline", "filters"]

            SceneCase {
                id: c
                required property string modelData
                label: modelData

                SceneDesktop {
                    id: desk
                    dock: false

                    overlay: SideDrawer {
                        x: desk.width - width
                        width: implicitWidth
                        height: desk.height
                        fullWidth: Look.historyWidth
                        Component.onCompleted: _progress = 1

                        HistoryPanelContent {
                            anchors.fill: parent
                            framed: false
                            look: c.modelData
                            history: Fake.history3
                            serving: true
                            dnd: false
                        }
                    }
                }
            }
        }
    }
}
