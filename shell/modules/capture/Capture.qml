pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "../../core"

// Screenshots. Data only, no visuals. Holds the area picker's state,
// the window rectangles it snaps to, the Hyprland border and rounding, and
// the three shortcuts. Picks are saved by the picker into the daemon's temp
// directory; the daemon then does the after-capture steps and is only told
// the plain file name.
Singleton {
    id: root

    readonly property var info: Daemon.state?.capture ?? ({
            screenshot: false,
            temp_dir: null
        })
    readonly property bool locked: (Daemon.state?.modes ?? []).indexOf("locked") >= 0

    property bool pickerOpen: false
    property bool freeze: false
    // Set by the picker while its close animation runs.
    property bool closing: false

    // Hyprland's window border width and rounding, so a snapped selection
    // matches the window. 2 and 0 until (or unless) hyprctl answers.
    property int borderWidth: 2
    property int rounding: 0

    property int counter: 0

    // Read from hyprctl at every open, like Caelestia's cursorpos: Quickshell's
    // window data never told the picker it had arrived, so it isn't used.
    // Monitor name -> the workspace name it shows (the special one if open).
    property var shownWorkspace: ({})
    // Mapped, visible windows: {ws, x, y, width, height, pinned, fullscreen,
    // floating} in global coordinates. Numbers and workspace names only.
    property var windowRects: []
    // The cursor in global coordinates ({x, y}), or null.
    property var cursor: null
    // The screen under the cursor ("" until known). Only its picker takes
    // exclusive keyboard focus: with one exclusive layer per screen, Hyprland
    // 0.57 sends pointer input to the last one only. Polled while open.
    property string activeScreen: ""
    // Set by a picker while pressed or saving: the active screen stays.
    property bool holding: false

    // The one selection, in global coordinates, shared by every screen's
    // picker so a move to another screen's window slides across. Starts as
    // the whole desktop (like Caelestia's full-screen start) until the
    // first snap.
    property real selSx: 0
    property real selSy: 0
    property real selEx: 0
    property real selEy: 0
    property bool selOverWindow: false
    property bool hasSelection: false

    function select(sx: real, sy: real, ex: real, ey: real, overWindow: bool): void {
        selOverWindow = overWindow;
        selSx = sx;
        selSy = sy;
        selEx = ex;
        selEy = ey;
        hasSelection = true;
    }

    function resetSelection(): void {
        const ss = Quickshell.screens;
        selSx = Math.min(...ss.map(s => s.x));
        selSy = Math.min(...ss.map(s => s.y));
        selEx = Math.max(...ss.map(s => s.x + s.width));
        selEy = Math.max(...ss.map(s => s.y + s.height));
        selOverWindow = false;
        hasSelection = false;
    }

    function screenAt(x: real, y: real): string {
        for (const s of Quickshell.screens) {
            if (x >= s.x && y >= s.y && x < s.x + s.width && y < s.y + s.height)
                return s.name;
        }
        return "";
    }

    Timer {
        interval: 50
        repeat: true
        running: root.pickerOpen && !root.closing
        onTriggered: {
            if (!cursorProc.running)
                cursorProc.running = true;
        }
    }

    // --- Picker ------------------------------------------------------------

    function open(freeze: bool): void {
        if (pickerOpen)
            return;
        if (!Daemon.connected || !info.screenshot) {
            console.warn("spectra: screenshot unavailable (daemon down or screenshots disabled)");
            return;
        }
        if (locked)
            return;
        // lastIpcObject is only filled after a refresh (answered a moment later).
        cursor = null;
        activeScreen = "";
        holding = false;
        resetSelection();
        monitorsProc.running = true;
        clientsProc.running = true;
        cursorProc.running = true;
        borderProc.running = true;
        roundingProc.running = true;
        root.freeze = freeze;
        closing = false;
        // Frozen: every screen is copied at once, so claim them all first.
        if (freeze)
            claim(Quickshell.screens.map(s => s.name), () => {
                if (!root.locked)
                    root.pickerOpen = true;
            });
        else
            pickerOpen = true;
    }

    // Closes at once, no animation.
    function cancel(): void {
        pickerOpen = false;
    }

    onLockedChanged: {
        if (locked)
            cancel();
    }

    // Windows on `screenName`'s visible workspace (the special workspace if
    // one is shown): [{x, y, width, height}] relative to the screen, in
    // snapping order (pinned, fullscreen, floating, then the rest). Numbers
    // only; titles are never read.
    function windowsOn(screenName: string): var {
        let screen = null;
        for (const s of Quickshell.screens) {
            if (s.name === screenName)
                screen = s;
        }
        const wsName = shownWorkspace[screenName];
        if (!screen || !wsName)
            return [];

        const found = [];
        for (const w of windowRects) {
            if (w.ws !== wsName)
                continue;
            found.push({
                x: w.x - screen.x,
                y: w.y - screen.y,
                width: w.width,
                height: w.height,
                pinned: w.pinned,
                fullscreen: w.fullscreen,
                floating: w.floating
            });
        }
        // Stable on ties, like the port: Array.sort is stable.
        found.sort((a, b) => (b.pinned - a.pinned) || (b.fullscreen - a.fullscreen) || (b.floating - a.floating));
        return found.map(w => ({
                    x: w.x,
                    y: w.y,
                    width: w.width,
                    height: w.height
                }));
    }

    // --- Own screen copies -------------------------------------------------

    // Tells the daemon spectra is about to copy `screenNames`, so the copy
    // does not count as a screen share, then runs `then`. Waits for the
    // daemon's ack (the notice must beat Hyprland's screencast event); after
    // 500 ms without one it goes ahead, and the copy counts as a share.
    // `then(acked)`: false after the timeout, so a caller (the lock) can
    // skip a copy that would count as a share.
    property var claims: []

    function claim(screenNames: var, then: var): void {
        claims.push(then);
        Daemon.send({
            type: "own_capture",
            monitors: screenNames
        });
        claimTimeout.restart();
    }

    function runClaim(acked: bool): void {
        const next = claims.shift();
        if (claims.length === 0)
            claimTimeout.stop();
        if (next)
            next(acked);
    }

    Connections {
        target: Daemon
        function onMessage(msg): void {
            if (msg.type === "own_capture_ok")
                root.runClaim(true);
        }
    }

    Timer {
        id: claimTimeout
        interval: 500
        onTriggered: {
            console.warn("spectra: screenshot: no reply to own_capture, the copy may count as a share");
            while (root.claims.length > 0)
                root.runClaim(false);
        }
    }

    // A fresh path in the daemon's temp directory ("" without one).
    function newTempPath(): string {
        const dir = info.temp_dir;
        if (!dir)
            return "";
        counter += 1;
        return dir + "/pick-" + Quickshell.processId + "-" + Date.now() + "-" + counter + ".png";
    }

    // The picker saved `fileName` (a plain name in the temp directory).
    function taken(fileName: string): void {
        Daemon.send({
            type: "screenshot_taken",
            file: fileName
        });
    }

    function monitorShot(): void {
        Daemon.send({
            type: "screenshot_monitor"
        });
    }

    // --- Hyprland options --------------------------------------------------

    Process {
        id: clientsProc
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const rects = [];
                    for (const c of JSON.parse(text)) {
                        if (!c.mapped || c.hidden || !c.at || !c.size)
                            continue;
                        rects.push({
                            ws: c.workspace?.name ?? "",
                            x: c.at[0],
                            y: c.at[1],
                            width: c.size[0],
                            height: c.size[1],
                            pinned: c.pinned ? 1 : 0,
                            fullscreen: c.fullscreen ? 1 : 0,
                            floating: c.floating ? 1 : 0
                        });
                    }
                    root.windowRects = rects;
                } catch (e) {
                    console.warn("spectra: screenshot: could not read the windows");
                }
            }
        }
    }

    Process {
        id: cursorProc
        command: ["hyprctl", "-j", "cursorpos"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const p = JSON.parse(text);
                    if (Number.isFinite(p.x) && Number.isFinite(p.y)) {
                        if (root.cursor?.x !== p.x || root.cursor?.y !== p.y)
                            root.cursor = {
                                x: p.x,
                                y: p.y
                            };
                        const at = root.screenAt(p.x, p.y);
                        if (at && !root.holding)
                            root.activeScreen = at;
                    }
                } catch (e) {
                    console.warn("spectra: screenshot: could not read the cursor position");
                }
            }
        }
    }

    Process {
        id: monitorsProc
        command: ["hyprctl", "-j", "monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const shown = {};
                    for (const m of JSON.parse(text)) {
                        const special = m.specialWorkspace?.name ?? "";
                        const active = m.activeWorkspace?.name ?? "";
                        if (special || active)
                            shown[m.name] = special || active;
                    }
                    root.shownWorkspace = shown;
                } catch (e) {
                    console.warn("spectra: screenshot: could not read the monitors");
                }
            }
        }
    }

    Process {
        id: borderProc
        command: ["hyprctl", "-j", "getoption", "general:border_size"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const v = JSON.parse(text).int;
                    if (!Number.isInteger(v))
                        throw new Error("no int");
                    root.borderWidth = v;
                } catch (e) {
                    console.warn("spectra: could not read the border size");
                }
            }
        }
    }

    Process {
        id: roundingProc
        command: ["hyprctl", "-j", "getoption", "decoration:rounding"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const v = JSON.parse(text).int;
                    if (!Number.isInteger(v))
                        throw new Error("no int");
                    root.rounding = v;
                } catch (e) {
                    console.warn("spectra: could not read the rounding");
                }
            }
        }
    }

    // --- Shortcuts (appid "spectra") ----------------------------------------

    GlobalShortcut {
        appid: "spectra"
        name: "screenshot"
        description: "Open the screenshot area picker"
        onPressed: root.open(false)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "screenshot_freeze"
        description: "Open the screenshot area picker (frozen screen)"
        onPressed: root.open(true)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "screenshot_monitor"
        description: "Screenshot the focused monitor"
        onPressed: root.monitorShot()
    }
}
