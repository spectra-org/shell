import QtQuick
import "../../core"
import "../../modules/media"
import "blocks"

// The shown player's volume, at the end of the controls row like YT
// Music's player bar: a glyph that shows the level (volume_off when muted,
// else mute/down/up) and mutes on a click, then a short slider.
// Source: the own player: its MPRIS Volume (mpv's); every other player:
// its PipeWire playback streams (Media.streamsOf, as pavucontrol's Playback
// tab). Not MPRIS Volume for browsers: Firefox/Zen store it but neither
// apply it nor report the page's (YouTube's) volume, and the page volume
// is not visible from outside the browser at all. Not the system's.
// Drag sets it (sent at most every 80 ms), the wheel steps 5 %. A change
// elsewhere shows at once. Neither: dimmed and inert, in place.
//   player:  MprisPlayer or null
//   streams: the player's stream nodes (default: Media.streamsOf(player);
//            the gallery passes fakes)
Slider {
    id: root

    property var player: null
    property var streams: Media.streamsOf(player)
    property real pending: -1
    // MPRIS has no mute: the level to go back to after a mute by click.
    property real unmuteTo: 0.5

    readonly property bool viaMpris: player !== null && Media.isOwn(player) && (player.volumeSupported ?? false) && (player.canControl ?? false)
    readonly property bool ok: viaMpris || (player !== null && Media.liveStreams(streams).length > 0)
    readonly property var shown: viaMpris ? ({
            volume: player.volume,
            muted: false
        }) : Media.streamLevel(streams)
    readonly property bool muted: ok && shown.muted
    readonly property real level: ok ? Math.max(0, Math.min(1, shown.volume)) : 0

    function set(v) {
        if (viaMpris)
            player.volume = Math.max(0, Math.min(1, v));
        else
            Media.setStreamVolume(streams, v);
    }

    orientation: Qt.Horizontal
    thickness: Look.mediaTrack
    icon: !ok || muted ? "volume_off" : level < 0.01 ? "volume_mute" : level < 0.5 ? "volume_down" : "volume_up"
    accent: ok && !muted ? Theme.primary : Theme.outline
    interactive: ok
    iconInteractive: ok
    opacity: ok ? 1 : Look.stateLayer.disabled
    value: muted ? 0 : pending >= 0 ? pending : level
    Accessible.role: Accessible.Slider
    Accessible.name: muted ? "Volume, muted" : "Volume"

    onPlayerChanged: pending = -1
    onMoved: v => {
        pending = v;
        if (!send.running)
            send.start();
    }
    onStepped: dir => {
        if (viaMpris) {
            const now = level;
            set(dir > 0 ? Math.min(1, now + 0.05) : Math.max(0, now - 0.05));
        } else {
            Media.stepStreamVolume(streams, dir);
        }
    }
    onIconClicked: {
        if (viaMpris) {
            if (level > 0.001) {
                unmuteTo = level;
                set(0);
            } else {
                set(unmuteTo > 0.001 ? unmuteTo : 0.5);
            }
        } else {
            Media.toggleStreamMute(streams);
        }
    }
    onPressedChanged: {
        if (!pressed && pending >= 0) {
            set(pending);
            settle.restart();
        }
    }

    Timer {
        id: send
        interval: 80
        onTriggered: {
            if (root.pending >= 0)
                root.set(root.pending);
        }
    }
    Timer {
        id: settle
        interval: 1000
        onTriggered: root.pending = -1
    }
}
