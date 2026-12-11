pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../capture"
import "../lock"
import "../notifications"

// The launcher's commands mode: the rows the daemon sends, their live
// state, carrying them out, and the countdown of guarded rows. Data
// only, no visuals.
Singleton {
    id: root

    readonly property var commands: Launcher.info.commands ?? []
    readonly property int countdownS: Math.max(1, Launcher.info.countdown_s ?? 5)

    readonly property var modes: Daemon.state?.modes ?? []

    // Live state shown at the row's end ("" = none).
    function state(id: string): string {
        switch (id) {
        case "dnd":
            return Notifications.dnd ? "On" : "Off";
        case "mode.gaming":
            return modes.includes("gaming") ? "On" : "Off";
        case "mode.sharing":
            return modes.includes("sharing") ? "On" : "Off";
        default:
            return "";
        }
    }

    // The countdown: the row it runs for and the time left.
    property var pending: null
    property real left: 0
    readonly property string pendingId: pending?.id ?? ""
    readonly property int leftS: Math.ceil(left)

    function start(cmd: var): void {
        pending = cmd;
        left = countdownS;
        tick.restart();
    }

    function cancel(): void {
        tick.stop();
        pending = null;
        left = 0;
    }

    function runNow(): void {
        const cmd = pending;
        cancel();
        if (cmd)
            execute(cmd);
    }

    Timer {
        id: tick
        interval: 100
        repeat: true
        onTriggered: {
            root.left = Math.max(0, root.left - interval / 1000);
            if (root.left <= 0)
                root.runNow();
        }
    }

    // Enter on a command row. Guarded rows count down first (a second Enter
    // on the counting row runs it now); "wallpapers" switches the mode.
    function activate(cmd: var): void {
        if (!cmd)
            return;
        if (pendingId === cmd.id) {
            runNow();
            return;
        }
        if (cmd.id === "wallpapers") {
            cancel();
            Launcher.enterWallpapers();
            return;
        }
        if (cmd.guarded) {
            start(cmd);
            return;
        }
        cancel();
        execute(cmd);
    }

    // Close the launcher, then carry the command out. Captures wait for the
    // launcher to slide away, or it would be in the picture.
    function execute(cmd: var): void {
        Launcher.hide();
        // A row another module added: the design hands it over.
        if (cmd.extra) {
            Launcher.extraActivated(cmd);
            return;
        }
        if (cmd.kind === "run") {
            Daemon.send({
                type: "launcher_run",
                id: cmd.id
            });
            return;
        }
        const id = cmd.id;
        if (id.startsWith("screenshot") || id.startsWith("record")) {
            later.what = id;
            later.restart();
            return;
        }
        shell(id);
    }

    Timer {
        id: later
        property string what: ""
        interval: 400
        onTriggered: root.shell(what)
    }

    function mode(name: string, setting: string): void {
        Daemon.send({
            type: "mode",
            mode: name,
            setting: setting
        });
    }

    function shell(id: string): void {
        switch (id) {
        case "dnd":
            Notifications.toggleDnd();
            break;
        case "history":
            Notifications.open();
            break;
        case "mode.gaming":
            mode("gaming", modes.includes("gaming") ? "off" : "on");
            break;
        case "mode.sharing":
            mode("sharing", modes.includes("sharing") ? "off" : "on");
            break;
        case "mode.auto":
            mode("gaming", "auto");
            mode("sharing", "auto");
            break;
        case "screenshot":
            Capture.open(false);
            break;
        case "screenshot.freeze":
            Capture.open(true);
            break;
        case "screenshot.monitor":
            Capture.monitorShot();
            break;
        case "record":
            Daemon.send({
                type: "record",
                region: false,
                sound: false,
                clipboard: false
            });
            break;
        case "record.region":
            Daemon.send({
                type: "record",
                region: true,
                sound: false,
                clipboard: false
            });
            break;
        case "record.sound":
            Daemon.send({
                type: "record",
                region: false,
                sound: true,
                clipboard: false
            });
            break;
        case "fingerprints":
            // The daemon bumps state.fingerprint.open; the window opens.
            Daemon.send({
                type: "fingerprint",
                op: "open"
            });
            break;
        case "welcome":
            // The daemon bumps state.welcome.open; the stepper opens.
            Daemon.send({
                type: "welcome",
                op: "open"
            });
            break;
        case "wallpaper.random":
            Daemon.send({
                type: "wallpaper_random"
            });
            break;
        case "power.lock":
            Lock.lock();
            break;
        case "power.logout":
            // Hyprland's own exit (0.57 Lua: hl.dsp.exit(); the old config: exit).
            Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.exit()" : "exit");
            break;
        case "settings":
        case "settings.wifi":
        case "settings.bluetooth":
        case "settings.devices":
        case "settings.accounts":
        case "settings.about":
            // The daemon bumps state.settings.open; the window opens there.
            Daemon.send({
                type: "settings",
                page: id === "settings" ? null : id.slice(9)
            });
            break;
        default:
            console.warn("launcher: no command " + id);
        }
    }
}
