import QtQuick
import "../shell/designs/minimal"

// The room's widget docked at the top right (`[widget] place = "dock"`),
// close up, one cell per `[widget] look`: compact (the default) and full.
// The fake house later in the day (FakeHome).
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
                        x: 960,
                        y: 0,
                        w: 960,
                        h: 540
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
