pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../contracts" as Contracts
import "blocks"

// One bar item from indicator@1 (197), drawn the same way for every
// provider. In a pill (`plain`): its glyph alone in a slot. On its own, a
// look (`cfg.look`; default ring with a level, else the glyph in a
// control-sized slot):
//   output:  the glyph
//   ring:    the glyph in a thin ring that fills with the level
//   outputs: a pill with a glyph per choice, the active one filled
//   bar:     the glyph over a short line that fills with the level
//   volume:  the level glyph over the label
//   value:   a reading: the glyph (tertiary) over the label in a pill
//            (the item's suggested `look`, the weather)
// Tones: active the status colour, normal the icon colour, warn yellow,
// urgent error, off dimmed; on its own an active item with one choice
// (nothing to switch to) takes the icon colour. Busy pulses. A battery's
// `charge` colours it instead: charging primary, low peach, critical error
// on a disc of errorContainer.
// Clicks (cfg.click, middle_click, right_click; default the item's
// primary, secondary and "popout"; an accessibility press is a click) and
// the wheel (cfg.scroll, default the item's scroll) run an action:
// "popout" (pins the item's popout), "none", or one the provider runs. In
// the outputs look a click on a choice picks it while the click runs the
// item's primary. Hover opens the popout (cfg.popout open = "hover").
//   item:    the indicator item, with `node` (its provider)
//   cfg:     the bar's table for it (null: the defaults)
//   popouts: the bar's BarPopoutState (null: no popout, e.g. the gallery)
//   plain:   in a pill: the glyph alone, like the pill's others
Item {
    id: root

    required property var item
    // Never null while a binding still runs as the item goes.
    readonly property var it: item ?? ({})
    property var cfg: null
    property var popouts: null
    property bool plain: false

    // Rebuilt only when they change, not on every patch (a level step).
    readonly property string choicesKey: JSON.stringify(it.choices ?? [])
    readonly property var choices: JSON.parse(choicesKey)
    readonly property bool single: choices.length <= 1
    readonly property real level: it.level ?? 0
    readonly property string look: cfg?.look ?? (it.look || (it.level !== null && it.level !== undefined ? "ring" : "glyph"))
    readonly property bool urgent: it.tone === "urgent"

    function toneColor(tone) {
        return tone === "active" ? Look.barStatusColor : tone === "warn" ? Theme.yellow : tone === "urgent" ? Theme.error : tone === "off" ? Theme.outline : Look.barIconColor;
    }
    readonly property string charge: it.charge ?? "none"
    readonly property var chargeColor: charge === "charging" ? Theme.primary : charge === "low" ? Theme.peach : charge === "critical" ? Theme.error : null
    readonly property color glyphColor: chargeColor ?? toneColor(it.tone)
    readonly property color tint: chargeColor ?? (it.tone === "active" && single ? Look.barIconColor : toneColor(it.tone))
    readonly property color levelColor: urgent ? Theme.error : Theme.primary
    // A filled outline glyph (a TV) would be a solid block.
    readonly property bool fill: Look.barIconFilled && !it.outline

    readonly property bool popoutOn: (it.popout ?? "") !== "" && (cfg?.popout?.enable ?? true) && popouts !== null
    readonly property var popoutData: ({
            node: it.node,
            id: it.id,
            popout: it.popout
        })

    function actionOf(button) {
        if (button === Qt.MiddleButton)
            return cfg?.middle_click ?? it.actions?.secondary ?? "";
        if (button === Qt.RightButton)
            return cfg?.right_click ?? "popout";
        return cfg?.click ?? it.actions?.primary ?? "";
    }

    // Centre in the bar window's coordinates.
    function centre() {
        return root.mapToItem(null, 0, root.height / 2).y;
    }

    function act(action, dir, choice) {
        if (action === "popout") {
            if (root.popoutOn)
                root.popouts.pin("indicator", root.it.id, root.popoutData, root.centre());
        } else if (action !== "none" && action !== "") {
            client.act(root.it.node, root.it.id, action, dir, choice);
        }
    }

    function wheelStep(wheel) {
        const action = root.cfg?.scroll ?? root.it.actions?.scroll ?? "";
        const dir = Math.sign(wheel.angleDelta.y);
        if (action === "" || action === "none") {
            wheel.accepted = false;
            return;
        }
        if (dir !== 0)
            root.act(action, dir, "");
    }

    Contracts.Indicator {
        id: client
    }

    implicitWidth: plain ? Look.barWsSlot : (body.item?.implicitWidth ?? 0)
    implicitHeight: plain ? Look.barWsSlot : (body.item?.implicitHeight ?? 0)

    Accessible.role: Accessible.Button
    Accessible.name: it.tooltip ?? ""
    Accessible.onPressAction: root.act(root.actionOf(Qt.LeftButton), 0, "")

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (!root.popoutOn || (root.cfg?.popout?.open ?? "hover") !== "hover")
                return;
            if (hovered)
                root.popouts.hover("indicator", root.it.id, root.popoutData, root.centre());
            else
                root.popouts.unhover(root.it.id);
        }
    }
    Component.onDestruction: {
        if (hover.hovered && root.popoutOn)
            root.popouts.unhover(root.it.id);
    }

    // Below the looks: every click and the wheel, but a click on a choice
    // (outputs look).
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => root.act(root.actionOf(mouse.button), 0, "")
        onWheel: wheel => root.wheelStep(wheel)
    }

    Rectangle {
        anchors.centerIn: parent
        width: Look.control.sm
        height: Look.control.sm
        radius: Look.radiusFull
        color: Theme.errorContainer
        visible: root.charge === "critical"
    }

    Loader {
        id: body
        anchors.centerIn: root.plain ? parent : undefined
        anchors.horizontalCenter: root.plain ? undefined : parent.horizontalCenter
        sourceComponent: root.plain ? glyphOnly : root.look === "outputs" ? pill : root.look === "bar" ? line : root.look === "volume" ? number : root.look === "value" ? reading : root.look === "ring" ? ring : root.look === "glyph" ? slot : glyph
    }

    Component {
        id: glyphOnly
        Icon {
            id: icon
            name: root.it.icon
            size: Look.barIconSize
            filled: !root.it.outline
            color: root.glyphColor

            SequentialAnimation on opacity {
                running: root.it.busy ?? false
                loops: Animation.Infinite
                onRunningChanged: if (!running)
                    icon.opacity = 1
                NumberAnimation {
                    to: 0.35
                    duration: 600
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 1
                    duration: 600
                    easing.type: Easing.InOutSine
                }
            }
        }
    }

    Component {
        id: slot
        Item {
            implicitWidth: Look.control.sm
            implicitHeight: Look.control.sm
            Loader {
                anchors.centerIn: parent
                sourceComponent: glyphOnly
            }
        }
    }

    Component {
        id: glyph
        Icon {
            name: root.it.icon
            size: Look.barIconSize
            filled: root.fill
            color: root.tint
        }
    }

    Component {
        id: ring
        Ring {
            size: Look.barAudioRingSize
            thickness: Look.barAudioRingThickness
            value: root.level
            accent: root.levelColor

            Icon {
                anchors.centerIn: parent
                name: root.it.icon
                size: Look.barIconSize
                filled: root.fill
                color: root.tint
            }
        }
    }

    Component {
        id: line
        Column {
            spacing: Look.space.xs

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: root.it.icon
                size: Look.barIconSize
                filled: root.fill
                color: root.tint
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Look.barAudioLineWidth
                height: Look.barAudioLineHeight
                radius: height / 2
                color: Theme.surfaceContainerHighest

                Rectangle {
                    width: parent.width * root.level
                    height: parent.height
                    radius: parent.radius
                    color: root.levelColor
                }
            }
        }
    }

    Component {
        id: pill
        BarIndicatorChoices {
            indicator: root
        }
    }

    Component {
        id: number
        Column {
            spacing: 0

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: root.it.levelIcon || root.it.icon
                size: Look.barIconSize
                filled: Look.barIconFilled
                color: root.urgent ? Theme.error : Look.barStatusColor
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                role: "caption"
                tabular: true
                color: Look.barIconColor
                text: root.it.label
            }
        }
    }

    Component {
        id: reading
        Pill {
            id: chip
            readonly property bool off: root.it.tone === "off"
            thickness: Look.barPillWidth
            spacing: 0

            Icon {
                visible: name !== ""
                name: root.it.icon
                size: Look.barIconSize
                filled: true
                color: chip.off ? Theme.outline : Theme.tertiary
            }
            Label {
                role: "caption"
                tabular: true
                color: chip.off ? Theme.outline : Theme.onSurface
                text: root.it.label
            }
        }
    }
}
