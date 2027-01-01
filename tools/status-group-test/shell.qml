import Quickshell
import QtQuick
import "statusGroup.js" as G

// Tests for the bar's status group. Run with run.sh (it copies
// shell/modules/bar/statusGroup.js next to this file). Prints
// "STATUSGROUP OK <n>" or "STATUSGROUP FAIL ..." lines.
ShellRoot {
    Component.onCompleted: {
        let n = 0;
        let fails = 0;
        function eq(name, got, want) {
            n++;
            const g = JSON.stringify(got), w = JSON.stringify(want);
            if (g !== w) {
                fails++;
                console.log("STATUSGROUP FAIL " + name + ": got " + g + " want " + w);
            }
        }
        const all = e => e.map(() => true);
        const laptop = ["workspaces", "spacer", "clock", "status", "audio", "nextcloud", "connect"];
        eq("laptop: one group", G.groups(laptop, all(laptop)).groups, [
            {
                from: 3,
                to: 6
            }
        ]);
        eq("laptop: first and last", G.groups(laptop, all(laptop)).per.slice(3).map(p => [p.first, p.last]), [[true, false], [false, false], [false, false], [false, true]]);
        eq("laptop: joined after the first", G.groups(laptop, all(laptop)).per.slice(3).map(p => p.joined), [false, true, true, true]);
        const desk = ["clock", "audio", "nextcloud", "connect"];
        eq("no status: no group", G.groups(desk, all(desk)).groups, []);
        eq("status alone: no group", G.groups(["clock", "status"], [true, true]).groups, []);
        eq("hidden nextcloud keeps the run", G.groups(laptop, [true, true, true, true, true, false, true]).groups.map(g => [g.from, g.to]), [[3, 6]]);
        eq("empty status: the rest still group", G.groups(laptop, [true, true, true, false, true, true, true]).groups.map(g => [g.from, g.to]), [[4, 6]]);
        eq("empty status, one entry: no group", G.groups(["status", "audio"], [false, true]).groups, []);
        eq("empty status past another entry: no group", G.groups(["status", "clock", "audio", "connect"], [false, true, true, true]).groups, []);
        const split = ["status", "audio", "clock", "connect"];
        eq("another entry breaks the run", G.groups(split, all(split)).groups.map(g => [g.from, g.to]), [[0, 1]]);
        const before = ["audio", "status"];
        eq("status after audio: one group", G.groups(before, all(before)).groups.map(g => [g.from, g.to]), [[0, 1]]);
        const layout = ["workspaces", "wifi", "bluetooth", "battery", "clock"];
        eq("layout group: one pill", G.groups(layout, all(layout), [[1, 3]]).groups.map(g => [g.from, g.to]), [[1, 3]]);
        eq("layout group: first and last", G.groups(layout, all(layout), [[1, 3]]).per.slice(1, 4).map(p => [p.first, p.last, p.joined]), [[true, false, false], [false, false, true], [false, true, true]]);
        eq("layout group: hidden ends shrink it", G.groups(layout, [true, false, true, true, true], [[1, 3]]).groups.map(g => [g.from, g.to]), [[2, 3]]);
        eq("layout group: one shown, no pill", G.groups(layout, [true, true, false, false, true], [[1, 3]]).groups, []);
        const mixed = ["status", "audio", "wifi", "battery", "connect"];
        eq("layout group breaks the status run", G.groups(mixed, all(mixed), [[2, 3]]).groups.map(g => [g.from, g.to]), [[0, 1], [2, 3]]);
        console.log(fails === 0 ? "STATUSGROUP OK " + n : "STATUSGROUP FAILED " + fails + " of " + n);
        Qt.quit();
    }
}
