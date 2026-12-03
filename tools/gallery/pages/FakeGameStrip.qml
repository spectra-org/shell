import QtQuick
import "../shell/designs/minimal/game"

// The HUD strip with fake values for the scene pages: 144 fps, the GPU at
// 71°, 1 h 42 min into the session, clips recording (as FakeGamePanel).
// Gallery only.
GameStripContent {
    // The content's timer sets nowMs to the real clock: the session starts
    // relative to it.

    fps: ({
            fps: 144,
            frametime_ms: 6.9,
            low1: 118,
            max_ms: 21,
            graph: []
        })
    gpuDetail: ({
            temp_c: 71
        })
    session: ({
            class: "steam_app_1145350",
            pid: 1,
            started: Math.floor(Date.now() / 1000) - 6130,
            away_since: null
        })
    nowMs: Date.now()
    clips: ({
            active: true
        })
}
