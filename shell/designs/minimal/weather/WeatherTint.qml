import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import "../../../core"
import ".."

// The "hero" look's condition tint: the condition's tone washes the top of the
// card and fades into the surface; a soft light where the glyph sits. No
// card edge: floating it follows the card's corners, docked it fades in
// from the top too, so the hairline above stays clean. Fill the card.
//   condition, isDay: from the weather data
//   radius:  the card's corners (0 = docked)
//   glowX, glowY: the light's centre (the glyph)
//   stale:   old data: no tint
ClippingRectangle {
    id: root

    property string condition: ""
    property bool isDay: true
    property bool stale: false
    property real glowX: width - WeatherLook.heroGlyph
    property real glowY: WeatherLook.heroGlyph

    readonly property var tone: WeatherFormat.toneOf(condition, isDay)
    readonly property bool docked: radius === 0

    color: "transparent"
    visible: condition !== "" && !stale

    Rectangle {
        width: parent.width
        height: Math.min(parent.height, WeatherLook.tintHeight)
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.alpha(root.tone.tint, root.docked ? 0 : WeatherLook.tint)
            }
            GradientStop {
                position: root.docked ? 0.15 : 0.05
                color: Qt.alpha(root.tone.tint, WeatherLook.tint)
            }
            GradientStop {
                position: 0.55
                color: Qt.alpha(root.tone.tint, WeatherLook.tint / 2)
            }
            GradientStop {
                position: 1
                color: Qt.alpha(root.tone.tint, 0)
            }
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: root.glowX
                centerY: root.glowY
                centerRadius: WeatherLook.tintHeight * 0.6
                focalX: root.glowX
                focalY: root.glowY
                GradientStop {
                    position: 0
                    color: Qt.alpha(root.tone.glow, WeatherLook.tint)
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
                y: Math.min(root.height, WeatherLook.tintHeight)
            }
            PathLine {
                x: 0
                y: Math.min(root.height, WeatherLook.tintHeight)
            }
            PathLine {
                x: 0
                y: 0
            }
        }
    }
}
