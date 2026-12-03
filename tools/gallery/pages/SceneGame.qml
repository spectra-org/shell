import QtQuick
import "../shell/core"

// A stand-in for a game running fullscreen on its monitor (the scene
// pages): the scene wallpaper's landscape in the other time of day (dawn
// with a dark Theme), darkened towards the edges, with nothing of the shell (fullscreen covers the bar and the dock;
// only overlay-layer surfaces such as the HUD strip show). Children go on
// top. Gallery only.
Item {
    id: game

    default property alias content: top.data

    width: 1920
    height: 1080
    clip: true

    SceneWallpaper {
        anchors.fill: parent
        night: !Theme.dark
    }

    // A vignette: darker towards the edges, as many games draw.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(0, 0, 0, 0.35)
            }
            GradientStop {
                position: 0.3
                color: Qt.rgba(0, 0, 0, 0)
            }
            GradientStop {
                position: 0.75
                color: Qt.rgba(0, 0, 0, 0)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, 0.45)
            }
        }
    }

    Item {
        id: top
        anchors.fill: parent
    }
}
