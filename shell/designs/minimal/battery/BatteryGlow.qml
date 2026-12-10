import QtQuick
import QtQuick.Shapes
import ".."
import "../weather"

// The Devices card's light, as the weather card's (WeatherGlow): a soft
// radial light around the laptop's glyph, fading out within `reach`.
// Fill the area (clip it to its corners outside).
//   color:        the light (primary; peach when low)
//   glowX, glowY: its centre
//   reach:        where it has faded out (default the area's height)
Shape {
    id: root

    property color color: "transparent"
    property real glowX: width
    property real glowY: 0
    property real reach: height

    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeWidth: -1
        fillGradient: RadialGradient {
            centerX: root.glowX
            centerY: root.glowY
            centerRadius: root.reach
            focalX: root.glowX
            focalY: root.glowY
            GradientStop {
                position: 0
                color: Qt.alpha(root.color, WeatherLook.tileGlow)
            }
            GradientStop {
                position: 1
                color: Qt.alpha(root.color, 0)
            }
        }
        startX: 0
        startY: 0
        PathLine {
            x: root.width
            y: 0
        }
        PathLine {
            x: root.width
            y: root.height
        }
        PathLine {
            x: 0
            y: root.height
        }
        PathLine {
            x: 0
            y: 0
        }
    }
}
