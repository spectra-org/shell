pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/sharepicker"

// The share picker's Windows by monitor (138, SPM2 for windows too): your
// desk (DP-2 left, DP-1 main and focused, DP-3 right) with a busy DP-1 that
// scrolls, a window on a special workspace and one on no known monitor
// below ("Other"); the last DP-1 window chosen; five monitors scrolled
// sideways; a filter that leaves some columns empty. Made-up windows,
// stand-in tiles.
Page {
    id: page

    function out(name, x, y, w, h) {
        return {
            name: name,
            x: x,
            y: y,
            w: w,
            h: h
        };
    }
    function win(handle, cls, title, ws, monitor, shown) {
        return {
            handle: handle,
            cls: cls,
            title: title,
            address: "a" + handle,
            ws: ws,
            monitor: monitor,
            special: ws.startsWith("special:"),
            shownOn: shown ? monitor : "",
            source: null
        };
    }

    readonly property var desk: [out("DP-1", 2560, 0, 3440, 1440), out("DP-2", 0, 0, 2560, 1440), out("DP-3", 6000, 0, 2560, 1440)]
    readonly property var deskWins: [win(1, "zen", "Pull request #42 · spectra", "1", "DP-1", true), win(2, "kitty", "~/Projects/spectra", "1", "DP-1", true), win(3, "obsidian", "Weekly notes", "2", "DP-1", false), win(4, "kitty", "btop", "2", "DP-1", false), win(5, "thunderbird", "Inbox", "8", "DP-1", false), win(6, "vesktop", "#general · Friends", "4", "DP-2", true), win(7, "steam", "Steam", "6", "DP-3", true), win(8, "zen", "Calendar", "7", "DP-3", false), win(9, "spectra-music", "Spectra Music", "special:music", "DP-1", false), win(10, "keepassxc", "Passwords", "", "", false)]

    readonly property var many: [out("HDMI-A-1", 0, 0, 1440, 2560), out("DP-2", 1440, 560, 2560, 1440), out("DP-1", 4000, 560, 3440, 1440), out("DP-3", 7440, 400, 2560, 1440), out("DP-4", 10000, 1200, 1920, 1080)]
    readonly property var manyWins: [win(1, "zen", "Pull request #42 · spectra", "1", "DP-1", true), win(2, "kitty", "~/Projects/spectra", "1", "DP-1", true), win(3, "vesktop", "#general · Friends", "11", "HDMI-A-1", true), win(4, "obsidian", "Weekly notes", "4", "DP-2", true), win(5, "steam", "Steam", "6", "DP-3", true), win(6, "mpv", "talk.mkv", "20", "DP-4", true)]

    Grid {
        columns: 2
        spacing: 32

        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.desk
            windows: page.deskWins
            section: "windows"
            main: "DP-1"
            restore: true
        }
        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.desk
            windows: page.deskWins
            section: "windows"
            main: "DP-1"
            Component.onCompleted: windowAt = 4
        }
        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.many
            windows: page.manyWins
            section: "windows"
            main: "DP-1"
            Component.onCompleted: windowAt = 5
        }
        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.desk
            windows: page.deskWins
            section: "windows"
            main: "DP-1"
            query: "kitty"
        }
    }
}
