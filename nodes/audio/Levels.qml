import QtQuick
import Spectra.Contracts
import "volumeSteps.js" as Steps
import "level.js" as Level

// level@1: the default output (`volume`) and input (`mic`); `show` when one
// of them changes.
LevelProvider {
    id: root

    // The audio node (Node.qml).
    required property var adapter
    readonly property var source: adapter.state
    property var seen: ({})

    node: "audio"
    state: ({
            levels: Level.levels(root.source)
        })

    function check(): void {
        const r = Level.changes(seen, source, Date.now());
        seen = r.seen;
        if (r.changed.length === 0)
            return;
        // The state first, so a consumer shows the new value.
        push();
        for (const id of r.changed)
            show(id);
    }
    onSourceChanged: Qt.callLater(root.check)

    // The PipeWire node behind a level, or null after failing `reply`.
    function device(id: string, reply: int): var {
        if (id === "volume" || id === "mic")
            return adapter.ready(id === "mic", root, reply);
        fail(reply, "no level " + id);
        return null;
    }

    onSetRequested: (id, value, reply) => {
        const n = root.device(id, reply);
        if (n)
            n.audio.volume = Math.max(0, Math.min(1, value));
    }
    // One wheel notch: 5 %; the output may stay above 100 %.
    onStepRequested: (id, dir, reply) => {
        const n = root.device(id, reply);
        if (n)
            n.audio.volume = Steps.moved(n.audio.volume, dir * 0.05, id === "volume" ? Math.max(1, n.audio.volume) : 1);
    }
    onToggleRequested: (id, reply) => {
        const n = root.device(id, reply);
        if (n)
            n.audio.muted = !n.audio.muted;
    }
}
