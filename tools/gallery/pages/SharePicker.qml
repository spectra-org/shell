pragma ComponentBehavior: Bound

import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/designs/minimal/sharepicker"

// The share picker (123, SP1, mockup SharePicker): Screens (the map, DP-1
// chosen), Windows (a window chosen; one with no preview), Workspaces, a
// filter with no match, no windows at all, the last seconds before it
// cancels, and SR1's hint pill. No thumbnails here (no screen to copy):
// the stand-in tiles. Made-up windows.
Page {
    id: page

    readonly property var outputs: [
        {
            name: "DP-1",
            x: 0,
            y: 0,
            w: 3440,
            h: 1440
        },
        {
            name: "DP-3",
            x: 3440,
            y: 0,
            w: 2560,
            h: 1440
        },
        {
            name: "DP-2",
            x: 6000,
            y: 180,
            w: 1920,
            h: 1080
        }
    ]
    function win(handle, cls, title, ws, monitor) {
        return {
            handle: handle,
            cls: cls,
            title: title,
            address: "a" + handle,
            ws: ws,
            monitor: monitor ?? "",
            special: ws.startsWith("special:"),
            shownOn: ws === "1" ? "DP-1" : ws === "3" ? "DP-3" : ws === "10" ? "DP-2" : "",
            source: null
        };
    }
    readonly property var windows: [win(1, "zen", "Pull request #42 · spectra", "1", "DP-1"), win(2, "kitty", "~/Projects/spectra", "1", "DP-1"), win(3, "vesktop", "#general · Friends", "3", "DP-3"), win(4, "spectra-music", "Spectra Music", "special:music", "DP-1"), win(5, "steam", "Steam", "10", "DP-2"), win(6, "obsidian", "Weekly notes", "")]
    readonly property var workspaces: [
        {
            id: 1,
            name: "1",
            outputs: ["DP-1"],
            monitor: "DP-1",
            shownOn: "DP-1",
            count: 2
        },
        {
            id: 2,
            name: "2",
            outputs: ["DP-1"],
            monitor: "DP-1",
            shownOn: "",
            count: 3,
            mock: [
                {
                    x: 0,
                    y: 0,
                    w: 0.5,
                    h: 1,
                    source: null
                },
                {
                    x: 0.5,
                    y: 0,
                    w: 0.5,
                    h: 0.5,
                    source: null
                },
                {
                    x: 0.5,
                    y: 0.5,
                    w: 0.5,
                    h: 0.5,
                    source: null
                }
            ]
        },
        {
            id: 3,
            name: "3",
            outputs: ["DP-3"],
            monitor: "DP-3",
            shownOn: "DP-3",
            count: 1
        },
        {
            id: 10,
            name: "10",
            outputs: ["DP-2"],
            monitor: "DP-2",
            shownOn: "DP-2",
            count: 1
        }
    ]

    Grid {
        columns: 2
        spacing: 32

        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.outputs
            windows: page.windows
            workspaces: page.workspaces
            main: "DP-1"
            restore: true
        }
        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.outputs
            windows: page.windows
            workspaces: page.workspaces
            section: "windows"
            restore: true
            Component.onCompleted: windowAt = 2
        }
        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.outputs
            windows: page.windows
            workspaces: page.workspaces
            section: "workspaces"
            Component.onCompleted: workspaceAt = 1
        }
        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.outputs
            windows: page.windows
            workspaces: page.workspaces
            section: "windows"
            query: "zz"
            remaining: 7
        }
        SharePickerSheet {
            width: implicitWidth
            height: implicitHeight
            outputs: page.outputs
            windows: []
            workspaces: page.workspaces
            section: "windows"
        }
        RegionHint {
            canShare: true
        }
    }
}
