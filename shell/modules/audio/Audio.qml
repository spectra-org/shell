pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import "keys.js" as Keys

// Default output (sink) and input (source) volume and mute, shared by the bar
// and the OSD. Data only, no visuals. Inert while a node isn't ready. The
// output sinks and input sources, switching between them, the output symbols.
Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool sinkReady: sink !== null && sink.ready && sink.audio !== null
    // PipeWire node id of the default sink; -1 with none. Changes on a switch.
    readonly property int sinkId: sink !== null ? sink.id : -1
    readonly property real volume: sinkReady ? sink.audio.volume : 0
    readonly property bool muted: sinkReady ? sink.audio.muted : false

    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool sourceReady: source !== null && source.ready && source.audio !== null
    readonly property int sourceId: source !== null ? source.id : -1
    readonly property real micVolume: sourceReady ? source.audio.volume : 0
    readonly property bool micMuted: sourceReady ? source.audio.muted : false

    // Output sinks and input sources in PipeWire's order: audio
    // devices, not streams.
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSink)
    readonly property var sources: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSource)

    function skipped(node, skip) {
        return (skip ?? []).includes(node.name);
    }

    // The outputs the bar shows and switches between: all sinks but the
    // skipped ones; the default stays in even when skipped.
    function outputs(skip) {
        return sinks.filter(s => s.id === sinkId || !skipped(s, skip));
    }

    // The same for the microphones (the popout's Input list).
    function inputs(skip) {
        return sources.filter(s => s.id === sourceId || !skipped(s, skip));
    }

    // The sink a switch goes to: the next one after the default in PipeWire's
    // order (dir -1: the previous one), wrapping, leaving out `skip`. null:
    // nothing to switch to.
    function nextTarget(skip, dir) {
        const step = dir < 0 ? -1 : 1;
        const list = sinks;
        const n = list.length;
        const at = list.findIndex(s => s.id === sinkId);
        const start = at >= 0 ? at : (step > 0 ? -1 : n);
        for (let i = 1; i <= n; i++) {
            const s = list[((start + step * i) % n + n) % n];
            if (s.id !== sinkId && !skipped(s, skip))
                return s;
        }
        return null;
    }

    function nextSink(skip, dir) {
        setSink(nextTarget(skip, dir));
    }

    // Makes `node` the default output (PipeWire moves the streams as far as
    // it does by itself on a default change).
    function setSink(node) {
        if (node && node.id !== sinkId)
            Pipewire.preferredDefaultAudioSink = node;
    }

    function setSource(node) {
        if (node && node.id !== sourceId)
            Pipewire.preferredDefaultAudioSource = node;
    }

    // An output's symbol: "headphones" | "speaker" | "tv". The `icons`
    // map (node name -> symbol) wins; else the node's form factor, else its
    // icon name, else its description and name; else a speaker.
    function kind(node, icons) {
        if (!node)
            return "speaker";
        return kindOf(node.name ?? "", node.description ?? "", node.properties ?? {}, icons);
    }

    function kindOf(name, description, props, icons) {
        const set = (icons ?? {})[name];
        if (set === "headphones" || set === "speaker" || set === "tv")
            return set;
        const ff = String(props["device.form-factor"] ?? "").toLowerCase();
        if (["headphone", "headset", "hands-free", "handset"].includes(ff))
            return "headphones";
        if (ff === "tv")
            return "tv";
        if (["speaker", "internal", "computer", "hifi", "portable", "car"].includes(ff))
            return "speaker";
        // Only telling icon names count (not the generic "audio-card").
        for (const key of ["device.icon-name", "device.icon_name", "node.icon-name"]) {
            const icon = String(props[key] ?? "").toLowerCase();
            if (/headphone|headset/.test(icon))
                return "headphones";
            if (/video-display|\btv\b|hdmi/.test(icon))
                return "tv";
            if (/speaker/.test(icon))
                return "speaker";
        }
        const text = (description + " " + name).toLowerCase();
        if (/headphone|headset|earbud|buds/.test(text))
            return "headphones";
        if (/hdmi|displayport/.test(text))
            return "tv";
        return "speaker";
    }

    // Clamped to [0, max]. A volume already above max drops to max.
    function changeVolume(delta, max) {
        if (!sinkReady)
            return;
        sink.audio.volume = Math.max(0, Math.min(max, sink.audio.volume + delta));
    }

    // A volume key: one `step` up (dir 1) or down (-1), clamped to
    // [0, max]; unmutes, like `wpctl set-mute 0` before a step.
    function stepVolume(dir, step, max) {
        if (!sinkReady)
            return;
        sink.audio.muted = false;
        sink.audio.volume = Keys.stepped(sink.audio.volume, dir, step, max);
    }

    // Clamped to [0, max] (default 1).
    function setVolume(v, max) {
        if (!sinkReady)
            return;
        sink.audio.volume = Math.max(0, Math.min(max ?? 1, v));
    }

    function toggleMute() {
        if (!sinkReady)
            return;
        sink.audio.muted = !sink.audio.muted;
    }

    // Clamped to [0, 1].
    function setMicVolume(v) {
        if (!sourceReady)
            return;
        source.audio.volume = Math.max(0, Math.min(1, v));
    }

    function toggleMicMute() {
        if (!sourceReady)
            return;
        source.audio.muted = !source.audio.muted;
    }

    // A node's volume, mute and properties are only bound while something
    // tracks it (properties: for the output symbols).
    PwObjectTracker {
        objects: [root.sink, root.source].filter(n => n !== null).concat(root.sinks.filter(n => n !== root.sink), root.sources.filter(n => n !== root.source))
    }
}
