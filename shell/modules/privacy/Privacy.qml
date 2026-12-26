pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import "../../core"
import "mic.js" as Mic

// The privacy entry's data (049): who records the microphone, the mic
// block, who has the camera open. No visuals. The mic block mutes every
// input source through PipeWire and puts each back as it was on allow;
// a source an app unmutes while blocked is muted again (`reMuted` counts
// it). The camera comes from the daemon (state.camera: process names only).
Singleton {
    id: root

    // Survives a Quickshell reload, so a reload never forgets a block
    // (the sources would stay muted with the chip saying allowed). MUST
    // stay the first child (see Lock.qml).
    PersistentProperties {
        id: persist
        reloadableId: "spectraPrivacyMic"

        property bool blocked: false
        // Source name -> muted before the block.
        property var saved: ({})
        property int reMuted: 0
    }

    // Input streams (apps recording) and the links into them; both need
    // tracking: an untracked link group reports "unlinked", not its state.
    readonly property var inStreams: Pipewire.nodes.values.filter(n => n.isStream && n.type === PwNodeType.AudioInStream)
    // The input devices: the block mutes each of them.
    readonly property var sources: Pipewire.nodes.values.filter(n => n.type === PwNodeType.AudioSource)
    readonly property var _inLinks: Pipewire.linkGroups.values.filter(g => g.target && root.inStreams.includes(g.target))
    PwObjectTracker {
        objects: root.inStreams.concat(root._inLinks, root.sources)
    }

    // Recording means an active link into the stream. Only paused links: it
    // holds the mic without recording (an emulator opens one at start). Links
    // not tracked yet wait a moment, like the properties (Mic.recording), so
    // nothing flashes.
    function _active(n): bool {
        return _inLinks.some(g => g.target === n && g.state === PwLinkState.Active);
    }
    readonly property var _streams: inStreams.map(n => ({
                name: n.name ?? "",
                description: n.description ?? "",
                props: n.properties ?? {},
                active: _active(n)
            }))
    readonly property var micApps: Mic.apps(_streams)
    // App name -> an id for its icon (only apps that give one).
    readonly property var micAppIds: Mic.appIds(_streams)
    readonly property bool micInUse: micApps.length > 0
    readonly property bool micBlocked: persist.blocked
    // Times an app unmuted a source during this block (muted again).
    readonly property int reMuted: persist.reMuted

    readonly property var camera: Daemon.state?.camera ?? ({
            watching: false,
            apps: []
        })
    readonly property var cameraApps: camera.apps ?? []
    readonly property bool cameraInUse: cameraApps.length > 0

    function _live() {
        return root.sources.filter(s => s && s.ready && s.audio);
    }

    function blockMic(): void {
        const saved = {};
        for (const s of _live()) {
            saved[s.name] = s.audio.muted;
            s.audio.muted = true;
        }
        persist.saved = saved;
        persist.reMuted = 0;
        persist.blocked = true;
    }

    // Unmutes only what the block muted.
    function allowMic(): void {
        persist.blocked = false;
        for (const s of _live()) {
            if (persist.saved[s.name] === false)
                s.audio.muted = false;
        }
        persist.saved = {};
        persist.reMuted = 0;
    }

    function toggleMic(): void {
        if (persist.blocked)
            allowMic();
        else
            blockMic();
    }

    // While blocked: a source that is unmuted (an app did it, or a new
    // device came) is muted again.
    readonly property var _open: persist.blocked ? _live().filter(s => !s.audio.muted) : []
    on_OpenChanged: {
        if (_open.length > 0)
            Qt.callLater(root._enforce);
    }
    function _enforce(): void {
        if (!persist.blocked)
            return;
        const saved = Object.assign({}, persist.saved);
        let again = 0;
        for (const s of _live()) {
            if (s.audio.muted)
                continue;
            if (s.name in saved)
                again++;
            else
                saved[s.name] = false;
            s.audio.muted = true;
        }
        persist.saved = saved;
        persist.reMuted += again;
    }
}
