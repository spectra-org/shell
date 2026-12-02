import QtQuick
import QtQuick.Shapes
import "../../../core"
import ".."

// The current tile's light: a soft radial light of the
// condition's glow colour around the glyph, fading out within `reach`.
// Draws nothing when stale or without a condition. Fill the area (clip it
// to its corners outside).
//   condition, isDay, stale
//   glowX, glowY: the light's centre (the glyph's)
//   reach:        where it has faded out (default the area's height)
Shape {
    id: root

    property string condition: ""
    property bool isDay: true
    property bool stale: false
    property real glowX: width
    property real glowY: 0
    property real reach: height

    readonly property var tone: WeatherFormat.toneOf(condition, isDay)

    visible: !stale && condition !== ""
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
                color: Qt.alpha(root.tone.glow, WeatherLook.tileGlow)
            }
            GradientStop {
                position: 1
                color: Qt.alpha(root.tone.glow, 0)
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
