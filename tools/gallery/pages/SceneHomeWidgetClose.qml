import QtQuick
import "../shell/designs/minimal"

// The room's widget docked at the top right (`[widget] place = "dock"`),
// close up, one cell per `[widget] look`: compact (the default) and full.
// The fake house later in the day (FakeHome). The crop is as tall as the
// full card (16:9, so most of the desktop), so neither look is cut.
Page {
    Grid {
        columns: 2
        spacing: Look.space.xl

        Repeater {
            model: ["compact", "full"]

            SceneCase {
                id: c
                required property string modelData
                label: modelData
                crop: ({
                        x: 256,
                        y: 0,
                        w: 1664,
                        h: 936
                    })

                SceneDesk {
                    sections: [
                        {
                            group: "home",
                            look: "card",
                            top: true,
                            props: {
                                look: c.modelData,
                                info: FakeHome.info(true)
                            }
                        }
                    ]
                }
            }
        }
    }
}
