pragma ComponentBehavior: Bound

import Quickshell.Services.Mpris
import QtQuick

// One watcher per player: records when it starts playing and forgets it
// (its time and any pending resume) when it vanishes.
Instantiator {
    id: watch

    // The Media singleton: its `playedAt`, `started`, `startTime`, `pauser`.
    required property var media

    model: Mpris.players

    delegate: Connections {
        id: watcher

        required property MprisPlayer modelData
        // Set once, not bound: if the player goes first, a binding reads
        // "" in onDestruction and the cleanup is skipped.
        property string name: ""

        target: modelData

        function mark(time) {
            if (name === "")
                return;
            const next = Object.assign({}, watch.media.playedAt);
            next[name] = time;
            watch.media.playedAt = next;
        }

        function onIsPlayingChanged() {
            if (watcher.modelData?.isPlaying)
                watcher.mark(Date.now());
        }

        Component.onCompleted: {
            name = modelData?.dbusName ?? "";
            if (modelData?.isPlaying)
                mark(watch.media.started ? Date.now() : watch.media.startTime);
        }

        Component.onDestruction: {
            if (name === "")
                return;
            if (watch.media.playedAt[name] !== undefined) {
                const next = Object.assign({}, watch.media.playedAt);
                delete next[name];
                watch.media.playedAt = next;
            }
            watch.media.pauser.forget(name);
        }
    }
}
