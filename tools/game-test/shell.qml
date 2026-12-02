import Quickshell
import QtQuick
import "stats/gamestreams.js" as G
import "stats/gameformat.js" as F

// Tests for the game overlay's JS. Run with run.sh. Prints
// "GAME OK <n>" or "GAME FAIL ..." lines, then quits.
ShellRoot {
    Component.onCompleted: {
        let n = 0;
        let fails = 0;
        function eq(name, got, want) {
            n++;
            const g = JSON.stringify(got), w = JSON.stringify(want);
            if (g !== w) {
                fails++;
                console.log("GAME FAIL " + name + ": got " + g + " want " + w);
            }
        }
        function st(id, app, bin, props) {
            return {
                id: id,
                name: app,
                props: Object.assign({
                    "application.name": app,
                    "application.process.binary": bin
                }, props || {})
            };
        }
        const hades = st(10, "Hades2.exe", "wine64-preloader", {
            "pipewire.sec.pid": "4242"
        });
        const vesktop = st(11, "vesktop", "electron", {
            "application.icon-name": "vesktop"
        });
        const zen = st(12, "Zen", "zen");
        const mc = st(13, "Minecraft", "java", {
            "application.process.id": "777"
        });
        const all = [hades, vesktop, zen, mc];

        eq("game by pid", G.gameIds({
            pid: 4242,
            names: ["steam_app_1145350"]
        }, all), [10]);
        eq("game by process id", G.gameIds({
            pid: 777,
            names: []
        }, all), [13]);
        eq("game by name", G.gameIds({
            pid: 1,
            names: ["steam_app_1", "Minecraft"]
        }, all), [13]);
        eq("game none", G.gameIds({
            pid: 1,
            names: ["steam_app_1"]
        }, all), []);
        eq("game no streams", G.gameIds({
            pid: 4242,
            names: []
        }, []), []);
        eq("voice", G.voiceIds(["vesktop", "discord"], all, [10]), [11]);
        eq("voice not the game", G.voiceIds(["zen"], all, [12]), []);
        eq("voice name", G.voiceName(["discord", "vesktop"], all), "vesktop");
        eq("voice name none", G.voiceName(["discord"], all), "");

        eq("duration s", F.duration(42), "0:42");
        eq("duration m", F.duration(723), "12:03");
        eq("duration h", F.duration(6130), "1:42:10");
        eq("session on screen", F.sessionTime({
            started: 1000,
            away_since: null
        }, 1090 * 1000), "1:30");
        eq("session away", F.sessionTime({
            started: 1000,
            away_since: 1060
        }, 9999 * 1000), "1:00");
        eq("num", [F.num(71.4), F.num(null), F.num(6.94, 1)], ["71", "--", "6.9"]);
        eq("vram", [F.vram(11.23, 24), F.vram(null, 24), F.vram(3.5, 8)], ["11.2 / 24", "--", "3.5 / 8.0"]);
        eq("frac", [F.frac(50, 100), F.frac(null, 100), F.frac(150, 100)], [0.5, null, 1]);
        eq("graph top", [F.graphTop(7), F.graphTop(41)], [33.3, 50]);
        eq("graph points", F.graphPoints([null, 10, 20], 20), [
            {
                x: 0.5,
                y: 0.5
            },
            {
                x: 1,
                y: 0
            }
        ]);

        console.log(fails === 0 ? "GAME OK " + n : "GAME FAIL " + fails + " of " + n);
        Qt.quit();
    }
}
