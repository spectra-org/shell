import QtQuick

// Density (166 DS2) on a 1366 × 768 laptop screen: the bar with the laptop
// entries, the launcher open and the weather widget docked, at
// `density` (DensityCompact, DensityComfortable).
SceneLauncher {
    id: scene

    property string density: "compact"
    readonly property var galleryState: ({
            look: {
                style: "filled",
                font: "rubik",
                density: scene.density
            }
        })

    width: 1366
    height: 768
    bar: ({
            entries: ["workspaces", "spacer", "privacy", "modes", "tray", "clock", "audio"]
        })
    sections: [
        {
            group: "weather",
            look: "panel",
            top: true,
            size: 360
        }
    ]
}
