import QtQuick
import QtQuick.Shapes
import "../shell/core"

// A crisp stand-in wallpaper for the scene pages (the gallery's pictures
// are 320 x 180): a sky, a glow with its disc, and layered ridges. Night
// in the Macchiato colours with a dark Theme, dawn in the Latte ones with a
// light Theme (`night` overrides it). Literal colours: a fake wallpaper,
// gallery only.
Item {
    id: wp

    property bool night: Theme.dark
    readonly property var sky: night ? ["#161725", "#232542", "#3d3762", "#6a4f7e"] : ["#b9c6f2", "#d6dcf6", "#f1e3ec", "#f8d8c8"]
    readonly property color glow: night ? "#c6a0f6" : "#fab387"
    readonly property color disc: night ? "#f4dbd6" : "#fff6ea"
    // Back to front.
    readonly property var ridges: night ? ["#4b4372", "#363159", "#262441", "#1a1a2c"] : ["#c7c3ee", "#a9b2e8", "#8b95d9", "#6f78c4"]
    readonly property real gx: width * 0.66
    readonly property real gy: height * 0.47

    width: 1920
    height: 1080

    // Catmull-Rom through the points, as cubic Béziers, closed at the bottom.
    function ridge(pts: var): string {
        const w = width, h = height;
        const p = pts.map(q => [q[0] * w, q[1] * h]);
        let d = "M 0 " + h + " L " + p[0][0] + " " + p[0][1];
        for (let i = 0; i < p.length - 1; i++) {
            const a = p[Math.max(0, i - 1)], b = p[i], c = p[i + 1], e = p[Math.min(p.length - 1, i + 2)];
            d += " C " + (b[0] + (c[0] - a[0]) / 6) + " " + (b[1] + (c[1] - a[1]) / 6) + " " + (c[0] - (e[0] - b[0]) / 6) + " " + (c[1] - (e[1] - b[1]) / 6) + " " + c[0] + " " + c[1];
        }
        return d + " L " + w + " " + h + " Z";
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0
                color: wp.sky[0]
            }
            GradientStop {
                position: 0.38
                color: wp.sky[1]
            }
            GradientStop {
                position: 0.62
                color: wp.sky[2]
            }
            GradientStop {
                position: 0.8
                color: wp.sky[3]
            }
        }
    }

    // A few faint stars, the same every render.
    Repeater {
        model: wp.night ? 70 : 0
        Rectangle {
            required property int index
            readonly property real r1: (Math.sin(index * 12.9898) * 43758.5453) % 1
            readonly property real r2: (Math.sin(index * 78.233) * 12543.123) % 1
            readonly property real r3: (Math.sin(index * 39.425) * 24634.634) % 1
            x: Math.abs(r1) * wp.width
            y: Math.abs(r2) * wp.height * 0.55
            width: 1.5 + Math.abs(r3) * 1.6
            height: width
            radius: width / 2
            color: "#e6e9f8"
            opacity: 0.25 + Math.abs(r3) * 0.5
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // The glow: wide and soft, then the disc in it.
        ShapePath {
            strokeWidth: -1
            fillGradient: RadialGradient {
                centerX: wp.gx
                centerY: wp.gy
                centerRadius: wp.width * 0.45
                focalX: wp.gx
                focalY: wp.gy - wp.height * 0.05
                GradientStop {
                    position: 0
                    color: Qt.alpha(wp.glow, wp.night ? 0.6 : 0.75)
                }
                GradientStop {
                    position: 0.12
                    color: Qt.alpha(wp.glow, wp.night ? 0.3 : 0.45)
                }
                GradientStop {
                    position: 0.45
                    color: Qt.alpha(wp.glow, wp.night ? 0.1 : 0.18)
                }
                GradientStop {
                    position: 1
                    color: Qt.alpha(wp.glow, 0)
                }
            }
            PathRectangle {
                width: wp.width
                height: wp.height
            }
        }
        ShapePath {
            strokeWidth: -1
            fillColor: wp.disc
            PathAngleArc {
                centerX: wp.gx
                centerY: wp.gy - wp.height * 0.05
                radiusX: wp.height * 0.03
                radiusY: wp.height * 0.03
                sweepAngle: 360
            }
        }

        Ridge {
            i: 0
            pts: [[0, 0.58], [0.12, 0.52], [0.27, 0.6], [0.43, 0.5], [0.58, 0.57], [0.74, 0.49], [0.88, 0.56], [1, 0.52]]
        }
        Ridge {
            i: 1
            pts: [[0, 0.66], [0.16, 0.6], [0.33, 0.69], [0.5, 0.62], [0.68, 0.7], [0.84, 0.6], [1, 0.65]]
        }
        Ridge {
            i: 2
            pts: [[0, 0.74], [0.2, 0.79], [0.38, 0.71], [0.6, 0.8], [0.8, 0.73], [1, 0.78]]
        }
        Ridge {
            i: 3
            pts: [[0, 0.86], [0.24, 0.82], [0.47, 0.9], [0.72, 0.84], [1, 0.9]]
        }
    }

    component Ridge: ShapePath {
        property int i
        property var pts: []
        strokeWidth: -1
        fillGradient: LinearGradient {
            x1: 0
            y1: wp.height * 0.45
            x2: 0
            y2: wp.height
            GradientStop {
                position: 0
                color: Qt.lighter(wp.ridges[i], wp.night ? 1.12 : 1.04)
            }
            GradientStop {
                position: 1
                color: Qt.darker(wp.ridges[i], wp.night ? 1.25 : 1.08)
            }
        }
        PathSvg {
            path: wp.ridge(pts)
        }
    }
}
