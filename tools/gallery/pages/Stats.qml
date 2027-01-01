import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/game"

// The game overlay in the side panel: with FPS, clips on
// and the voice app running; without MangoHud, clips off, the session
// away; and the drawer caught mid-slide.
Page {
    id: page

    // 120 s of worst frames: ~7 ms with a few spikes, the first 20 s empty.
    readonly property var graph: Array.from({
        length: 120
    }, (_, i) => i < 20 ? null : 6.9 + ((i * 37) % 11) / 10 + (i % 29 === 0 ? 18 : 0) + (i === 97 ? 30 : 0))
    readonly property var fps: ({
            fps: 144,
            frametime_ms: 6.9,
            low1: 118,
            max_ms: 37.6,
            graph: graph
        })
    readonly property var detail: ({
            temp_c: 71,
            clock_mhz: 2480,
            power_w: 278,
            vram_used_gb: 11.2,
            vram_total_gb: 24
        })
    readonly property var session: ({
            class: "steam_app_1145350",
            pid: 1,
            started: 1000,
            away_since: null
        })
    readonly property var rows: [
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
    readonly property var quiet: [
        {
            key: "game",
            glyph: "sports_esports",
            name: "Game",
            ok: false,
            volume: 0,
            muted: false
        },
        {
            key: "voice",
            glyph: "headset_mic",
            name: "Voice",
            ok: false,
            volume: 0,
            muted: false
        },
        {
            key: "mic",
            glyph: "mic",
            name: "Mic",
            ok: true,
            volume: 0.6,
            muted: false
        }
    ]

    Row {
        spacing: Look.space.xl

        GameOverlayContent {
            width: Look.statsWidth
            height: 900
            gameName: "Hades II"
            gameIcon: ""
            session: page.session
            nowMs: (1000 + 6130) * 1000
            fps: page.fps
            gpu: 97
            gpuDetail: page.detail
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
            soundRows: page.rows
        }

        GameOverlayContent {
            width: Look.statsWidth
            height: 900
            gameName: "Vintage Story"
            session: ({
                    class: "Vintagestory",
                    pid: 1,
                    started: 1000,
                    away_since: 1723
                })
            nowMs: 5000 * 1000
            fps: null
            gpu: null
            gpuDetail: null
            cpu: 12
            ram: 48
            cpuHistory: FakeDesk.samples(12, 5, 1)
            ramHistory: FakeDesk.samples(48, 2, 3)
            historySize: 60
            clips: ({
                    enable: false,
                    active: false,
                    length_s: 30,
                    saved: null,
                    error: null
                })
            soundRows: page.quiet
        }

        Rectangle {
            id: screen
            width: 420
            height: 900
            color: Theme.surface
            clip: true

            SideDrawer {
                anchors.fill: parent
                shown: false
                fullWidth: Look.statsWidth
                Component.onCompleted: _progress = 0.45

                GameOverlayContent {
                    anchors.fill: parent
                    color: "transparent"
                    gameName: "Hades II"
                    session: page.session
                    nowMs: (1000 + 61) * 1000
                    fps: page.fps
                    gpu: 97
                    gpuDetail: page.detail
                    cpu: 42
                    ram: 63
                    cpuHistory: FakeDesk.samples(40, 15, 0)
                    ramHistory: FakeDesk.samples(60, 3, 2)
                    historySize: 60
                    clips: ({
                            enable: true,
                            active: true,
                            length_s: 30,
                            saved: "Replay_2026-11-22_14-02-11.mp4",
                            error: null
                        })
                    soundRows: page.rows
                }
            }
        }
    }
}
