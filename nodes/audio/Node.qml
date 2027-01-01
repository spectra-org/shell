import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import Spectra.Contracts
import "item.js" as Item
import "keys.js" as Keys

// audio@1 from PipeWire through Quickshell.Services.Pipewire, the bar's
// audio item (indicator@1) from that state and [bar.audio] (config@1), the
// OSD's levels (Levels.qml) and the volume keys (VolumeKeys.qml).
// Streams carry the app's name only: a media name can be a track title.
QtObject {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool sinkReady: sink !== null && sink.ready && sink.audio !== null
    readonly property bool sourceReady: source !== null && source.ready && source.audio !== null
    // Devices, not streams, in PipeWire's order.
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSink)
    readonly property var sources: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSource)
    readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream && (n.type === PwNodeType.AudioOutStream || n.type === PwNodeType.AudioInStream))

    function device(n: var): var {
        return {
            id: n.id,
            name: n.name ?? "",
            label: n.description || n.name || "",
            form: Item.formOf(n.name ?? "", n.description ?? "", n.properties ?? {})
        };
    }

    function level(n: var, ready: bool): var {
        return {
            ready: ready,
            volume: ready ? Math.max(0, n.audio.volume) : 0,
            muted: ready ? n.audio.muted : false
        };
    }

    function stream(n: var): var {
        const p = n.properties ?? {};
        return {
            id: n.id,
            app: p["application.name"] ?? n.name ?? "",
            input: n.type === PwNodeType.AudioInStream,
            volume: n.ready && n.audio ? Math.max(0, n.audio.volume) : 0,
            muted: n.ready && n.audio ? n.audio.muted : false
        };
    }

    readonly property var settings: config.state ?? ({})

    readonly property Config config: Config {
        node: "audio"
    }

    readonly property AudioProvider audio: AudioProvider {
        id: audio
        node: "audio"
        state: ({
                sinks: root.sinks.map(root.device),
                sources: root.sources.map(root.device),
                defaultSink: root.sink?.id ?? null,
                defaultSource: root.source?.id ?? null,
                output: root.level(root.sink, root.sinkReady),
                input: root.level(root.source, root.sourceReady),
                streams: root.streams.map(root.stream)
            })

        onSetVolumeRequested: (input, volume, reply) => {
            const n = root.ready(input, audio, reply);
            if (n)
                n.audio.volume = Math.max(0, volume);
        }
        onChangeVolumeRequested: (input, delta, max, unmute, reply) => {
            const n = root.ready(input, audio, reply);
            if (!n)
                return;
            if (unmute)
                n.audio.muted = false;
            n.audio.volume = Keys.moved(n.audio.volume, delta, max);
        }
        onSetMutedRequested: (input, muted, reply) => {
            const n = root.ready(input, audio, reply);
            if (n)
                n.audio.muted = muted;
        }
        onSetDefaultRequested: (input, id, reply) => {
            const n = (input ? root.sources : root.sinks).find(d => d.id === id);
            if (!n)
                return audio.fail(reply, "no device " + id);
            root.setDefault(input, n);
        }
    }

    readonly property IndicatorProvider indicator: IndicatorProvider {
        id: indicator
        node: "audio"
        state: ({
                items: [Item.item(audio.state, root.settings)]
            })

        onActRequested: (id, action, dir, choice, reply) => {
            const s = root.settings;
            const st = audio.state;
            if (action === "next-output" || action === "output") {
                const d = Item.nextTarget(st.sinks, st.defaultSink, s.skip, action === "output" ? -dir : 1);
                const n = d ? root.sinks.find(x => x.id === d.id) : null;
                if (n)
                    root.setDefault(false, n);
            } else if (action === "pick") {
                const n = root.sinks.find(x => String(x.id) === choice);
                if (n)
                    root.setDefault(false, n);
            } else if (action === "mute") {
                if (root.sinkReady)
                    root.sink.audio.muted = !root.sink.audio.muted;
            } else if (action === "volume") {
                if (root.sinkReady && dir !== 0)
                    root.sink.audio.volume = Keys.moved(root.sink.audio.volume, dir * (s.step ?? 0.05), s.max ?? 1);
            } else {
                indicator.fail(reply, "no action " + action);
            }
        }
    }

    // The default device (input: the source), or null after failing
    // `provider`'s `reply`.
    function ready(input: bool, provider: var, reply: int): var {
        if (input ? sourceReady : sinkReady)
            return input ? source : sink;
        provider.fail(reply, input ? "no input" : "no output");
        return null;
    }

    // A volume key: the output unmuted and moved by `delta` up to `max`.
    function change(delta: real, max: real): void {
        if (!sinkReady)
            return;
        sink.audio.muted = false;
        sink.audio.volume = Keys.moved(sink.audio.volume, delta, max);
    }

    // The default output's (input's) mute.
    function toggle(input: bool): void {
        if (input ? sourceReady : sinkReady) {
            const n = input ? source : sink;
            n.audio.muted = !n.audio.muted;
        }
    }

    readonly property Levels levels: Levels {
        adapter: root
    }

    readonly property VolumeKeys keys: VolumeKeys {
        adapter: root
        levels: root.levels
    }

    // PipeWire moves the streams as far as it does by itself.
    function setDefault(input: bool, n: var): void {
        if (input && n.id !== source?.id)
            Pipewire.preferredDefaultAudioSource = n;
        else if (!input && n.id !== sink?.id)
            Pipewire.preferredDefaultAudioSink = n;
    }

    // A node's volume, mute and properties are bound only while tracked.
    readonly property PwObjectTracker tracker: PwObjectTracker {
        objects: root.sinks.concat(root.sources, root.streams)
    }
}
