import QtQuick
import QtQuick.Effects
import "../../../core"
import ".."

// The "cover" look's art bleed: the cover, blurred, behind the top of the card,
// fading out by about the seek bar, so the controls sit on the plain
// surface. Floating it follows the card's corners; docked (radius 0) it
// fades in from the top too, so the hairline above stays clean. Nothing
// without art. Fill the card.
//   source: the art's URL ("" = none)
//   radius: the card's corners (0 = docked)
//   active: the look has it ("cover")
Item {
    id: root

    property string source: ""
    property real radius: 0
    property bool active: true

    readonly property bool docked: radius === 0

    visible: active && source !== "" && art.status === Image.Ready

    Image {
        id: art
        anchors.fill: parent
        visible: false
        asynchronous: true
        cache: true
        fillMode: Image.PreserveAspectCrop
        // Small: it is blurred anyway.
        sourceSize: Qt.size(64, 64)
        source: root.source
    }

    Item {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            anchors.fill: parent
            radius: root.radius
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: Qt.rgba(0, 0, 0, root.docked ? 0 : 1)
                }
                GradientStop {
                    position: root.docked ? 0.12 : 0.02
                    color: Qt.rgba(0, 0, 0, 1)
                }
                GradientStop {
                    position: Look.mediaBleedFade
                    color: Qt.rgba(0, 0, 0, 0)
                }
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: art
        opacity: Look.mediaBleed
        blurEnabled: true
        blurMax: 64
        blur: Look.mediaBleedBlur
        saturation: 0.2
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
        autoPaddingEnabled: false
    }
}
