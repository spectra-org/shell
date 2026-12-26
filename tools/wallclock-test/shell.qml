import Quickshell
import QtQuick

// Tests for shell/core/WallClock.qml. Run with run.sh (it copies the file next
// to this one). The wall clock is faked and jumps as over a sleep, with no
// wake signal. Prints "WALLCLOCK OK <n>" or "WALLCLOCK FAIL ..." lines.
ShellRoot {
    id: probe

    // 2026-03-01 10:00:58.500 local.
    property real fake: new Date(2026, 2, 1, 10, 0, 58, 500).getTime()
    property int n: 0
    property int fails: 0
    property int minuteChanges: 0
    property int stepAt: 0

    function shows(name: string, minute: string, second: string): void {
        n++;
        const got = Qt.formatDateTime(WallClock.minute, "d hh:mm:ss") + " / " + Qt.formatDateTime(WallClock.second, "d hh:mm:ss");
        if (got !== minute + " / " + second) {
            fails++;
            console.log("WALLCLOCK FAIL " + name + ": got " + got + " want " + minute + " / " + second);
        }
    }

    Connections {
        target: WallClock
        function onMinuteChanged(): void {
            probe.minuteChanges++;
        }
    }

    Component.onCompleted: WallClock.read = () => new Date(probe.fake)

    // Longer than one tick, far shorter than the minute a timer aimed at the
    // next minute would still wait.
    Timer {
        running: true
        repeat: true
        interval: 1300
        onTriggered: {
            switch (probe.stepAt++) {
            case 0:
                probe.shows("start", "1 10:00:00", "1 10:00:58");
                probe.minuteChanges = 0;
                probe.fake += 500;
                break;
            case 1:
                probe.shows("next second", "1 10:00:00", "1 10:00:59");
                probe.n++;
                if (probe.minuteChanges !== 0) {
                    probe.fails++;
                    console.log("WALLCLOCK FAIL minute changed within the minute");
                }
                // Asleep over night.
                probe.fake = new Date(2026, 2, 2, 7, 30, 12).getTime();
                break;
            case 2:
                probe.shows("after a sleep", "2 07:30:00", "2 07:30:12");
                // The system clock set back.
                probe.fake = new Date(2026, 2, 2, 6, 15, 5).getTime();
                break;
            default:
                probe.shows("clock set back", "2 06:15:00", "2 06:15:05");
                console.log(probe.fails === 0 ? "WALLCLOCK OK " + probe.n : "WALLCLOCK FAIL " + probe.fails + " of " + probe.n);
                Qt.quit();
            }
        }
    }
}
