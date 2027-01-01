import QtQuick
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "fakeLevels.js" as Fake

// The OSD on the hero desk, one close-up per look and one laid out
// horizontally (the drawer; the docs site, 147), and the drawer as a
// brightness key shows it (the default entries: volume and brightness;
// the Brightness page): the right edge, vertically
// centred, as OsdPanel puts it; the drawer joined to the edge, the others
// Look.osdEdge off it. Volume, mic and brightness; no window, so the
// close-up shows the desktop round it.
Page {
    id: page

    readonly property var crop: ({
            x: 960,
            y: 270,
            w: 960,
            h: 540
        })

    // The brightness drawer closer: 640 x 360 round it, grabbed 1280 px wide.
    readonly property var tight: ({
            x: 1280,
            y: 360,
            w: 640,
            h: 360
        })

    Grid {
        columns: 3
        spacing: Look.space.xl

        Repeater {
            model: ["drawer", "discs", "card", "bare", "sliders", "horizontal", "brightness"]

            SceneCase {
                id: c
                required property string modelData
                readonly property bool flat: modelData === "horizontal"
                readonly property bool bright: modelData === "brightness"
                readonly property bool drawer: modelData === "drawer" || flat || bright
                label: modelData
                crop: bright ? page.tight : page.crop

                SceneDesk {
                    id: desk
                    dock: false

                    overlay: Item {
                        anchors.fill: parent

                        EdgeDrawer {
                            visible: c.drawer
                            edge: "right"
                            shown: true
                            boxWidth: inDrawer.width
                            boxHeight: inDrawer.height
                            width: implicitWidth
                            height: implicitHeight
                            x: desk.width - width
                            y: Math.round((desk.height - height) / 2)

                            Osd {
                                id: inDrawer
                                look: "drawer"
                                vertical: !c.flat
                                rows: c.bright ? ["volume", "brightness"] : ["volume", "mic", "brightness"]
                            }
                        }

                        Osd {
                            visible: !c.drawer
                            look: c.modelData
                            x: desk.width - width - Look.osdEdge
                            y: Math.round((desk.height - height) / 2)
                        }
                    }
                }
            }
        }
    }

    component Osd: OsdPanelContent {
        vertical: true
        rows: ["volume", "mic", "brightness"]
        levels: Fake.state(Fake.audio(0.54, false, 0.8, false), [Fake.screen("DP-1", 70)])
        monitor: "DP-1"
    }
}
