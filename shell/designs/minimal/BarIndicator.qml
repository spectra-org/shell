pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/audio"
import "blocks"

// The bar's audio entry, five looks (`cfg.look`, default ring):
//   output:  the output's symbol (headphones, speaker, TV)
//   ring:    the symbol in a thin ring that fills with the volume
//   outputs: a pill with a symbol per output, the active one filled
//   bar:     the symbol over a short line that fills with the volume
//   volume:  the speaker over the volume number
// Muted: the crossed symbol (volume_off, headset_off, tv_off) in error. No
// ready output: no_sound. One output (nothing to switch to): the quiet colour.
// Clicks (cfg.click, middle_click, right_click; an accessibility press is a
// left click): next-output (outputs look: a left click on a circle picks that
// output), mute, popout (opens the popout pinned) or none. Wheel (cfg.scroll):
// volume by cfg.step up to cfg.max, output (down: next, up: previous) or
// none. Hover opens the popout (cfg.popout open = "hover"); the entry keeps
// working while it is open.
//   cfg:       the bar's audio config
//   popouts:   the bar's BarPopoutState (null: no popout, e.g. the gallery)
//   sinkReady, volume, muted: values shown (default: live)
//   outputs:   [{id, kind, label, active}] shown instead of the live ones
//              (null = live), e.g. by the gallery
//   plain:     inside the status pill: whatever the look, the output's
//              glyph alone like the pill's others (no level: the OSD and
//              popout show the volume); muted crossed, in error
Item {
    id: root

    required property var cfg
    property var popouts: null
    property bool sinkReady: Audio.sinkReady
    property real volume: Audio.volume
    property bool muted: Audio.muted
    property var outputs: null
    property bool plain: false

    readonly property var shown: outputs ?? Audio.outputs(cfg.skip).map(s => ({
                id: s.id,
                kind: Audio.kind(s, root.cfg.icons),
                label: s.description || s.name,
                active: s.id === Audio.sinkId
            }))

    readonly property string look: cfg.look ?? "ring"
    readonly property var active: shown.find(o => o.active) ?? null
    readonly property string kind: active?.kind ?? "speaker"
    // Nothing to switch to.
    readonly property bool single: shown.length <= 1
    readonly property int percent: Math.round(volume * 100)
    readonly property real level: sinkReady ? Math.min(1, volume) : 0

    readonly property string symbol: !sinkReady ? "no_sound" : glyph(kind, muted)
    readonly property color tint: !sinkReady || (single && !muted) ? Look.barIconColor : muted ? Theme.error : Look.barStatusColor
    readonly property color levelColor: muted ? Theme.error : Theme.primary
    // A filled TV glyph is a solid block: the TV stays outlined.
    readonly property bool fill: Look.barIconFilled && (kind !== "tv" || !sinkReady)

    function glyph(k, crossed) {
        if (k === "headphones")
            return crossed ? "headset_off" : "headphones";
        if (k === "tv")
            return crossed ? "tv_off" : "tv";
        return crossed ? "volume_off" : "speaker";
    }

    function next() {
        Audio.nextSink(root.cfg.skip, 1);
    }

    readonly property bool popoutOn: (cfg.popout?.enable ?? true) && popouts !== null

    // Centre in the bar window's coordinates.
    function centre() {
        return root.mapToItem(null, 0, root.height / 2).y;
    }

    function act(action) {
        if (action === "next-output")
            root.next();
        else if (action === "mute")
            Audio.toggleMute();
        else if (action === "popout" && root.popoutOn)
            root.popouts.pin("audio", "audio", null, root.centre());
    }

    function pick(id) {
        Audio.setSink(Audio.sinks.find(s => s.id === id) ?? null);
    }

    function wheelStep(wheel) {
        const dir = Math.sign(wheel.angleDelta.y);
        if (dir === 0)
            return;
        if (root.cfg.scroll === "output")
            Audio.nextSink(root.cfg.skip, -dir);
        else if ((root.cfg.scroll ?? "volume") === "volume")
            Audio.changeVolume(dir * root.cfg.step, root.cfg.max);
    }

    implicitHeight: body.item?.implicitHeight ?? 0

    Accessible.role: Accessible.Button
    Accessible.name: {
        if (!sinkReady)
            return "No audio";
        const out = active?.label ? "Audio output " + active.label : "Audio output";
        return out + (muted ? ", muted" : ", volume " + percent + "%");
    }
    Accessible.onPressAction: root.act(root.cfg.click ?? "next-output")

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (!root.popoutOn || (root.cfg.popout?.open ?? "hover") !== "hover")
                return;
            if (hovered)
                root.popouts.hover("audio", "audio", null, root.centre());
            else
                root.popouts.unhover("audio");
        }
    }
    Component.onDestruction: {
        if (hover.hovered && root.popoutOn)
            root.popouts.unhover("audio");
    }

    // Below the looks: every click and the wheel, but a left click on an
    // output circle (outputs look).
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => root.act(mouse.button === Qt.MiddleButton ? (root.cfg.middle_click ?? "mute") : mouse.button === Qt.RightButton ? (root.cfg.right_click ?? "popout") : (root.cfg.click ?? "next-output"))
        onWheel: wheel => root.wheelStep(wheel)
    }

    Loader {
        id: body
        anchors.horizontalCenter: parent.horizontalCenter
        sourceComponent: root.plain ? glyphOnly : root.look === "output" ? plain : root.look === "outputs" ? pill : root.look === "bar" ? line : root.look === "volume" ? number : ring
    }

    Component {
        id: glyphOnly
        Item {
            implicitWidth: Look.barWsSlot
            implicitHeight: Look.barWsSlot

            Icon {
                anchors.centerIn: parent
                name: root.symbol
                size: Look.barIconSize
                // Filled like the pill's other glyphs; a filled TV is a block.
                filled: root.kind !== "tv" || !root.sinkReady
                color: !root.sinkReady ? Look.barIconColor : root.muted ? Theme.error : Look.barStatusColor
            }
        }
    }

    Component {
        id: plain
        Icon {
            name: root.symbol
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
                name: root.symbol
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
                name: root.symbol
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
        Pill {
            padding: Look.space.xs
            spacing: Look.space.xs

            // No output or one: just its symbol, as the "output" look.
            Icon {
                visible: root.single || !root.sinkReady
                name: root.symbol
                size: Look.barIconSize
                filled: root.fill
                color: root.tint
            }

            Repeater {
                model: root.single || !root.sinkReady ? [] : root.shown

                Rectangle {
                    id: slot
                    required property var modelData
                    readonly property bool isActive: modelData.active

                    width: Look.barAudioSlot
                    height: Look.barAudioSlot
                    radius: Look.radiusFull
                    color: !isActive ? "transparent" : root.muted ? Theme.error : Theme.primary

                    Accessible.role: Accessible.Button
                    Accessible.name: slot.modelData.label + (slot.isActive ? " (active)" : "")
                    Accessible.onPressAction: root.pick(slot.modelData.id)

                    Icon {
                        anchors.centerIn: parent
                        name: root.glyph(slot.modelData.kind, slot.isActive && root.muted)
                        size: Look.barIconSize
                        filled: (Look.barIconFilled || slot.isActive) && slot.modelData.kind !== "tv"
                        color: !slot.isActive ? Look.barIconColor : root.muted ? Theme.onError : Theme.onPrimary
                    }

                    // Only while a left click switches outputs; else the
                    // entry's own action runs (the MouseArea below).
                    MouseArea {
                        anchors.fill: parent
                        enabled: (root.cfg.click ?? "next-output") === "next-output"
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pick(slot.modelData.id)
                        onWheel: wheel => root.wheelStep(wheel)
                    }
                }
            }
        }
    }

    Component {
        id: number
        Column {
            spacing: 0

            Icon {
                anchors.horizontalCenter: parent.horizontalCenter
                name: !root.sinkReady ? "no_sound" : root.muted ? "volume_off" : root.percent === 0 ? "volume_mute" : root.volume < 0.5 ? "volume_down" : "volume_up"
                size: Look.barIconSize
                filled: Look.barIconFilled
                color: root.sinkReady && root.muted ? Theme.error : Look.barStatusColor
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                role: "caption"
                tabular: true
                color: Look.barIconColor
                text: root.sinkReady ? String(root.percent) : "--"
            }
        }
    }
}
