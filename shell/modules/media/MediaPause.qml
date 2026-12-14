import Quickshell
import QtQuick
import "../../core"

// The pause rule: edges of `state.media.pause` while a state exists: a
// daemon gone (null) is no release, so locked music stays paused. The first
// pause:true is a rising edge. Only players spectra paused (by dbusName) are
// resumed. After each (re)connect a release waits 2 s: a fresh daemon sends
// pause:false before the shell's lock and idle reports reach it, so a daemon
// restart while locked must not resume. The hold's end re-checks.
Scope {
    id: pauser

    // The Media singleton: its `players` and `defaultInfo`.
    required property var media
    property bool pauseOn: false
    property var pausedByUs: []

    function apply() {
        const s = Daemon.state;
        if (s === null || s === undefined)
            return;
        const info = s.media ?? media.defaultInfo;
        const want = info.pause === true;
        if (want === pauseOn)
            return;
        if (!want && releaseHold.running)
            return;
        pauseOn = want;
        // enable = false: nothing acts; a pending resume is dropped.
        if (!info.enable) {
            pausedByUs = [];
            return;
        }
        const players = media.players;
        if (want) {
            const names = [];
            for (let i = 0; i < players.length; i++) {
                const p = players[i];
                if (p.isPlaying && p.canPause) {
                    names.push(p.dbusName);
                    p.pause();
                }
            }
            pausedByUs = names;
        } else {
            for (let i = 0; i < players.length; i++) {
                const p = players[i];
                if (pausedByUs.includes(p.dbusName) && !p.isPlaying && p.canPlay)
                    p.play();
            }
            pausedByUs = [];
        }
    }

    // A player that vanished: its pending resume is dropped.
    function forget(name) {
        if (pausedByUs.includes(name))
            pausedByUs = pausedByUs.filter(n => n !== name);
    }

    // A (re)connect: hold releases for 2 s.
    function hold() {
        releaseHold.restart();
    }

    Timer {
        id: releaseHold
        interval: 2000
        onTriggered: pauser.apply()
    }
}
