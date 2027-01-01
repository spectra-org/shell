pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Spectra.Contracts
import Spectra.Design
import "item.js" as Item

// The audio popout the audio node ships (the bar's popout host loads it):
// `cfg.popout.sections` in their order: "outputs" (an Output heading and a
// row per output: its symbol, its name, a check on the active one; a click
// switches), "volume" (mute button, slider up to cfg.max, the number),
// "inputs" and "mic" (the same for the microphones; the mic slider is
// 0-100 %). A divider where the sections go from outputs to inputs or
// back. Skipped outputs (cfg.skip) and inputs (cfg.skip_inputs) are left
// out (the active one stays).
//   cfg:     the bar's audio config
//   shown:   an audio@1 state drawn instead of the live one (gallery)
//   popouts: the bar's BarPopoutState (the host passes it to every node popout;
//            the mixer needs none of it)
Column {
    id: root

    required property var cfg
    property var shown: null
    property var popouts: null

    readonly property Audio audio: Audio {}
    readonly property var st: shown ?? audio.state
    readonly property bool sinkReady: st.output?.ready ?? false
    readonly property real volume: sinkReady ? st.output.volume : 0
    readonly property bool muted: sinkReady && st.output.muted
    readonly property bool sourceReady: st.input?.ready ?? false
    readonly property real micVolume: sourceReady ? st.input.volume : 0
    readonly property bool micMuted: sourceReady && st.input.muted

    function rows(devices, activeId) {
        return devices.map(d => ({
                    id: d.id,
                    kind: Item.form(d, root.cfg.icons),
                    label: d.label,
                    active: d.id === activeId
                }));
    }
    readonly property var shownOutputs: rows(Item.shown(st.sinks, st.defaultSink, cfg.skip), st.defaultSink)
    readonly property var shownInputs: rows(Item.shown(st.sources, st.defaultSource, cfg.skip_inputs), st.defaultSource)
    readonly property real max: cfg.max ?? 1
    readonly property var sections: cfg.popout?.sections ?? ["outputs", "volume", "inputs", "mic"]

    // BarPopoutBody fits the popout to this.
    readonly property real naturalWidth: Look.barAudioMenuWidth

    spacing: 0

    function outputGlyph(k) {
        return k === "headphones" ? "headphones" : k === "tv" ? "tv" : "speaker";
    }
    function inputGlyph(k) {
        return k === "headphones" ? "headset_mic" : "mic";
    }
    function isOutputPart(s) {
        return s === "outputs" || s === "volume";
    }
    function clamp(v, max) {
        return Math.max(0, Math.min(max, v));
    }

    Repeater {
        model: root.sections

        Column {
            id: part
            required property string modelData
            required property int index

            width: root.width
            spacing: 0

            // Between the output and the input parts.
            Line {
                visible: part.index > 0 && root.isOutputPart(part.modelData) !== root.isOutputPart(root.sections[part.index - 1])
                width: part.width
            }

            Loader {
                width: part.width
                sourceComponent: part.modelData === "outputs" ? outputList : part.modelData === "volume" ? volumeRow : part.modelData === "inputs" ? inputList : micRow
            }
        }
    }

    Component {
        id: outputList
        DeviceList {
            title: "Output"
            empty: "No output"
            model: root.shownOutputs
            glyph: k => root.outputGlyph(k)
            onPicked: id => root.audio.setDefault(false, id)
        }
    }

    Component {
        id: inputList
        DeviceList {
            title: "Input"
            empty: "No input"
            model: root.shownInputs
            glyph: k => root.inputGlyph(k)
            onPicked: id => root.audio.setDefault(true, id)
        }
    }

    Component {
        id: volumeRow
        LevelRow {
            ready: root.sinkReady
            value: root.volume
            max: root.max
            muted: root.muted
            icon: root.muted ? "volume_off" : "volume_up"
            name: "output"
            onMoved: v => root.audio.setVolume(false, root.clamp(v, root.max))
            onStepped: dir => root.audio.changeVolume(false, dir * root.cfg.step, root.max, false)
            onMuteClicked: root.audio.setMuted(false, !root.muted)
        }
    }

    Component {
        id: micRow
        LevelRow {
            ready: root.sourceReady
            value: root.micVolume
            max: 1
            muted: root.micMuted
            icon: root.micMuted ? "mic_off" : "mic"
            name: "microphone"
            onMoved: v => root.audio.setVolume(true, root.clamp(v, 1))
            onStepped: dir => root.audio.changeVolume(true, dir * root.cfg.step, 1, false)
            onMuteClicked: root.audio.setMuted(true, !root.micMuted)
        }
    }

    component Line: Item {
        height: 2 * Look.space.sm + Look.stroke.hairline

        Rectangle {
            x: Look.space.xs
            width: parent.width - 2 * Look.space.xs
            height: Look.stroke.hairline
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.outlineVariant
        }
    }
}
