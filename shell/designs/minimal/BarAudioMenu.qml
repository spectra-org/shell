pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../modules/audio"
import "blocks"

// The audio popout, inside BarPopout: `cfg.popout.sections` in their
// order: "outputs" (an Output heading and a row per output: its symbol, its
// name, a check on the active one; a click switches), "volume" (mute button,
// slider up to cfg.max, the number), "inputs" and "mic" (the same for the
// microphones; the mic slider is 0-100 %). A divider where the sections go
// from outputs to inputs or back. Skipped outputs (cfg.skip) and inputs
// (cfg.skip_inputs) are left out (the active one stays).
//   cfg:     the bar's audio config
//   sinkReady, volume, muted, sourceReady, micVolume, micMuted: values
//            shown (default: live)
//   outputs, inputs: [{id, kind, label, active}] shown instead of the live
//            ones (null = live), e.g. by the gallery
Column {
    id: root

    required property var cfg
    property bool sinkReady: Audio.sinkReady
    property real volume: Audio.volume
    property bool muted: Audio.muted
    property bool sourceReady: Audio.sourceReady
    property real micVolume: Audio.micVolume
    property bool micMuted: Audio.micMuted
    property var outputs: null
    property var inputs: null

    function rows(nodes, activeId) {
        return nodes.map(s => ({
                    id: s.id,
                    kind: Audio.kind(s, root.cfg.icons),
                    label: s.description || s.name,
                    active: s.id === activeId
                }));
    }
    readonly property var shownOutputs: outputs ?? rows(Audio.outputs(cfg.skip), Audio.sinkId)
    readonly property var shownInputs: inputs ?? rows(Audio.inputs(cfg.skip_inputs), Audio.sourceId)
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
            onPicked: id => Audio.setSink(Audio.sinks.find(s => s.id === id) ?? null)
        }
    }

    Component {
        id: inputList
        DeviceList {
            title: "Input"
            empty: "No input"
            model: root.shownInputs
            glyph: k => root.inputGlyph(k)
            onPicked: id => Audio.setSource(Audio.sources.find(s => s.id === id) ?? null)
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
            onMoved: v => Audio.setVolume(v, root.max)
            onStepped: dir => Audio.changeVolume(dir * root.cfg.step, root.max)
            onMuteClicked: Audio.toggleMute()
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
            onMoved: v => Audio.setMicVolume(v)
            onStepped: dir => Audio.setMicVolume(Audio.micVolume + dir * root.cfg.step)
            onMuteClicked: Audio.toggleMicMute()
        }
    }

    // A heading and a row per device; a click on one emits picked(id).
    component DeviceList: Column {
        id: list

        property string title: ""
        property string empty: ""
        property var model: []
        property var glyph: k => k

        signal picked(int id)

        spacing: 0

        Item {
            width: list.width
            height: Look.icon.lg

            Label {
                x: Look.space.sm
                anchors.verticalCenter: parent.verticalCenter
                role: "label"
                color: Theme.onSurfaceVariant
                text: list.title
            }
        }

        Label {
            visible: list.model.length === 0
            x: Look.space.sm
            height: Look.control.sm
            verticalAlignment: Text.AlignVCenter
            color: Theme.onSurfaceVariant
            text: list.empty
        }

        Repeater {
            model: list.model

            ListRow {
                id: row
                required property var modelData

                width: list.width
                height: Look.control.sm
                radius: Look.menuRowRadius
                lit: row.modelData.active
                Accessible.name: row.modelData.label + (row.modelData.active ? " (active)" : "")
                onClicked: list.picked(row.modelData.id)

                Icon {
                    id: symbol
                    x: Look.space.sm
                    anchors.verticalCenter: parent.verticalCenter
                    name: list.glyph(row.modelData.kind)
                    size: Look.menuIconSize
                    filled: row.modelData.kind !== "tv"
                    color: row.modelData.active ? Theme.primary : Theme.onSurfaceVariant
                }
                Label {
                    anchors.left: symbol.right
                    anchors.leftMargin: Look.menuGap
                    anchors.right: check.left
                    anchors.rightMargin: Look.menuGap
                    anchors.verticalCenter: parent.verticalCenter
                    color: row.fg
                    text: row.modelData.label
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
                Icon {
                    id: check
                    anchors.right: parent.right
                    anchors.rightMargin: Look.space.sm
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.modelData.active
                    name: "check"
                    size: Look.menuIconSize
                    color: Theme.primary
                }
            }
        }
    }

    // Mute button, slider (0..max shown as 0..1), the number.
    component LevelRow: Item {
        id: level

        property bool ready: false
        property real value: 0
        property real max: 1
        property bool muted: false
        property string icon: ""
        property string name: ""

        signal moved(real v)
        signal stepped(int dir)
        signal muteClicked

        implicitHeight: Look.control.sm + Look.space.sm + Look.space.xs

        TextMetrics {
            id: widest
            font: number.font
            text: "100%"
        }

        RowLayout {
            x: Look.space.xs
            width: parent.width - 2 * Look.space.xs
            y: Look.space.sm
            height: Look.control.sm
            spacing: Look.menuGap

            IconButton {
                size: "sm"
                icon: level.icon
                enabled: level.ready
                accessibleName: (level.muted ? "Unmute " : "Mute ") + level.name
                onClicked: level.muteClicked()
            }
            Slider {
                Layout.fillWidth: true
                orientation: Qt.Horizontal
                thickness: Look.space.lg
                interactive: level.ready
                value: level.max > 0 ? level.value / level.max : 0
                accent: level.muted ? Theme.outline : Theme.primary
                Accessible.role: Accessible.Slider
                Accessible.name: level.name + " volume"
                onMoved: v => level.moved(v * level.max)
                onStepped: dir => level.stepped(dir)
            }
            Label {
                id: number
                Layout.preferredWidth: widest.advanceWidth
                horizontalAlignment: Text.AlignRight
                role: "label"
                tabular: true
                color: Theme.onSurfaceVariant
                text: level.ready ? Math.round(level.value * 100) + "%" : "--"
            }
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
