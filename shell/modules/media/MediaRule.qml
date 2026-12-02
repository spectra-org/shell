import QtQuick
import "../../core"

// A rule's one-shot pause or play (`state.media_request`, 127): acted on
// once per new id. The first state only notes the id, so a reconnect or a
// daemon restart replays nothing.
QtObject {
    id: rule

    // The Media singleton: its `players` and `active`.
    required property var media
    property int seen: -1

    function apply(): void {
        const r = Daemon.state?.media_request;
        if (!r || !Daemon.live)
            return;
        const fresh = seen >= 0 && r.id > seen;
        seen = r.id;
        if (!fresh || !(Daemon.state?.media?.enable ?? true))
            return;
        if (r.action === "pause") {
            for (let i = 0; i < media.players.length; i++) {
                const p = media.players[i];
                if (p.isPlaying && p.canPause)
                    p.pause();
            }
        } else if (r.action === "play" && media.active?.canPlay) {
            media.active.play();
        }
    }
}
