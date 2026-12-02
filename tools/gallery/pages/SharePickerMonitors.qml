pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/sharepicker"

// The share picker's Workspaces by monitor (138, SPM2, mockup
// SharePickerMonitors): your desk (DP-2 left, DP-1 main and focused, DP-3
// right) with a busy DP-1 that scrolls and two special workspaces below; the
// last DP-1 workspace chosen (its column scrolled to it); five monitors, one
// portrait and one offset, the row scrolled sideways to the chosen one; a
// workspace on no listed monitor ("Other"). Made-up data, stand-in tiles.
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
    function ws(name, monitor, shownOn, count) {
        const mock = [];
        for (let i = 0; i < count; i++)
            mock.push({
                x: i / count,
                y: 0,
                w: 1 / count,
                h: 1,
                source: null
            });
        return {
            id: name.length,
            name: name,
            outputs: [monitor],
            monitor: monitor,
            shownOn: shownOn,
            count: count,
            mock: shownOn === "" ? mock : []
        };
    }

    readonly property var desk: [out("DP-1", 2560, 0, 3440, 1440), out("DP-2", 0, 0, 2560, 1440), out("DP-3", 6000, 0, 2560, 1440)]
    readonly property var deskWs: [ws("1", "DP-1", "DP-1", 2), ws("2", "DP-1", "", 1), ws("3", "DP-1", "", 0), ws("8", "DP-1", "", 3), ws("9", "DP-1", "", 1), ws("4", "DP-2", "DP-2", 1), ws("5", "DP-2", "", 1), ws("6", "DP-3", "DP-3", 1), ws("7", "DP-3", "", 2), ws("special:music", "DP-1", "", 1), ws("special:chat", "DP-3", "", 2)]

    readonly property var many: [out("HDMI-A-1", 0, 0, 1440, 2560), out("DP-2", 1440, 560, 2560, 1440), out("DP-1", 4000, 560, 3440, 1440), out("DP-3", 7440, 400, 2560, 1440), out("DP-4", 10000, 1200, 1920, 1080)]
    readonly property var manyWs: [ws("1", "DP-1", "DP-1", 2), ws("2", "DP-1", "", 1), ws("11", "HDMI-A-1", "HDMI-A-1", 1), ws("12", "HDMI-A-1", "", 2), ws("4", "DP-2", "DP-2", 1), ws("6", "DP-3", "DP-3", 1), ws("20", "DP-4", "DP-4", 1), ws("21", "DP-4", "", 0), ws("30", "eDP-9", "", 1)]

    Grid {
        columns: 2
        spacing: 32

        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.desk
            workspaces: page.deskWs
            section: "workspaces"
            main: "DP-1"
            restore: true
        }
        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.desk
            workspaces: page.deskWs
            section: "workspaces"
            main: "DP-1"
            Component.onCompleted: workspaceAt = 4
        }
        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.many
            workspaces: page.manyWs
            section: "workspaces"
            main: "DP-1"
            Component.onCompleted: workspaceAt = 6
        }
        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.many
            workspaces: page.manyWs
            section: "workspaces"
            main: "HDMI-A-1"
            Component.onCompleted: workspaceAt = 8
        }
    }
}
