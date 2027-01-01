import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/game"

// The game overlay's side panel with fake stats for the scene pages: a game
// running 1 h 42 min at 144 fps, the GPU busy, clips on and the voice app
// in the mixer (as the Stats page's first panel). Gallery only.
GameOverlayContent {
    id: panel

    // The content's timer sets nowMs to the real clock: the session starts
    // relative to it.

    // 120 s of worst frames: ~7 ms with a few spikes, the first 20 s empty.
    readonly property var graph: Array.from({
        length: 120
    }, (_, i) => i < 20 ? null : 6.9 + ((i * 37) % 11) / 10 + (i % 29 === 0 ? 18 : 0) + (i === 97 ? 30 : 0))

    gameName: "Hades II"
    gameIcon: ""
    session: ({
            class: "steam_app_1145350",
            pid: 1,
            started: Math.floor(Date.now() / 1000) - 6130,
            away_since: null
        })
    nowMs: Date.now()
    fps: ({
            fps: 144,
            frametime_ms: 6.9,
            low1: 118,
            max_ms: 37.6,
            graph: panel.graph
        })
    gpu: 97
    gpuDetail: ({
            temp_c: 71,
            clock_mhz: 2480,
            power_w: 278,
            vram_used_gb: 11.2,
            vram_total_gb: 24
        })
    cpu: 42
    ram: 63
    cpuHistory: FakeDesk.samples(40, 15, 0)
    ramHistory: FakeDesk.samples(60, 3, 2)
    historySize: 60
    clips: ({
            enable: true,
            active: true,
            length_s: 30,
            saved: null,
            error: null
        })
    soundRows: [
        {
            key: "game",
            glyph: "sports_esports",
            name: "Game",
            ok: true,
            volume: 0.72,
            muted: false
        },
        {
            key: "voice",
            glyph: "headset_mic",
            name: "vesktop",
            ok: true,
            volume: 0.48,
            muted: false
        },
        {
            key: "mic",
            glyph: "mic",
            name: "Mic",
            ok: true,
            volume: 0.6,
            muted: true
        }
    ]
}
