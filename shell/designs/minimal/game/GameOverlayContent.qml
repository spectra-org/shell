import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/stats"
import "../../../modules/stats/gameformat.js" as F
import ".."

// The game overlay panel's inside ([gaming.overlay] place = "panel"):
// the game and session time, FPS with the frame-time graph, the GPU, CPU
// and RAM, clips, sound. Every value defaults to the live one; the gallery
// passes fakes. StatsPanel is the window around it.
Rectangle {
    id: root

    property string gameName: Stats.gameName
    property string gameIcon: Stats.gameIcon
    property var session: Stats.session
    property real nowMs: Date.now()
    property var fps: Stats.fps
    property var gpu: Stats.gpu
    property var gpuDetail: Stats.gpuDetail
    property var cpu: Stats.cpu
    property var ram: Stats.ram
    property var cpuHistory: History.cpu
    property var ramHistory: History.ram
    property int historySize: History.size
    property var clips: Stats.clips
    // The mixer rows (GameSound); live from GameAudio.
    property var soundRows: {
        const g = GameAudio.level(GameAudio.game), v = GameAudio.level(GameAudio.voice);
        return [
            {
                key: "game",
                glyph: "sports_esports",
                name: "Game",
                ok: GameAudio.live(GameAudio.game).length > 0,
                volume: g.volume,
                muted: g.muted
            },
            {
                key: "voice",
                glyph: "headset_mic",
                name: GameAudio.voiceName !== "" ? GameAudio.voiceName : "Voice",
                ok: GameAudio.live(GameAudio.voice).length > 0,
                volume: v.volume,
                muted: v.muted
            },
            {
                key: "mic",
                glyph: "mic",
                name: "Mic",
                ok: GameAudio.micReady,
                volume: GameAudio.micVolume,
                muted: GameAudio.micMuted
            }
        ];
    }

    color: Look.surfaceColor("low")

    // The session clock; only while shown.
    Timer {
        interval: 1000
        repeat: true
        running: root.visible && root.session !== null
        onTriggered: root.nowMs = Date.now()
    }

    function nodes(key) {
        return key === "game" ? GameAudio.game : GameAudio.voice;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Look.padding
        spacing: Look.spacing

        GameHeader {
            Layout.fillWidth: true
            name: root.gameName
            icon: root.gameIcon
            time: F.sessionTime(root.session, root.nowMs)
            away: root.session?.away_since != null
        }
        // No FPS data (no MangoHud in the game): no FPS card at all.
        GameFps {
            Layout.fillWidth: true
            visible: root.fps !== null && root.fps !== undefined
            fps: root.fps
        }
        GameGpu {
            Layout.fillWidth: true
            load: root.gpu
            detail: root.gpuDetail
        }
        GameLoad {
            Layout.fillWidth: true
            cpu: root.cpu
            ram: root.ram
            cpuHistory: root.cpuHistory
            ramHistory: root.ramHistory
            size: root.historySize
        }
        GameClips {
            Layout.fillWidth: true
            clips: root.clips
            onSave: Stats.saveClip()
            onScreenshot: Stats.screenshot()
        }
        GameSound {
            Layout.fillWidth: true
            rows: root.soundRows
            onMoved: (key, v) => key === "mic" ? GameAudio.setMic(v) : GameAudio.setVolume(root.nodes(key), v)
            onStepped: (key, dir) => key === "mic" ? GameAudio.setMic(GameAudio.micVolume + 0.05 * dir) : GameAudio.step(root.nodes(key), dir)
            onMuteClicked: key => key === "mic" ? GameAudio.toggleMic() : GameAudio.toggleMute(root.nodes(key))
        }
        Item {
            Layout.fillHeight: true
        }
    }
}
