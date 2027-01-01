import QtQuick
import Quickshell
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/launcher"

// The launcher's modes, bottom drawer: commands (">"),
// a guarded row counting down, the calculator inline in apps, the
// filled look with the field on top; then the wallpaper mode (the
// wallpaper picker: monitor chips, Pictures | Sets, the strip; target DP-2,
// and with the field on top, target all). Fake rows (the daemon sends the
// real ones); DND off, game mode on (Fake.state). Pictures: icons/wallpapers.
Page {
    id: page

    readonly property string pics: Quickshell.shellDir + "/icons/wallpapers/"
    property var saved: null

    // The monitors' pictures, set before the screens are made (a Loader
    // waits for it), so the strips start on DP-2's.
    property bool ready: false
    Component.onCompleted: {
        saved = Daemon.state;
        const s = Object.assign({}, Daemon.state);
        s.wallpaper = {
            "DP-1": {
                path: pics + "w1.png",
                fit: "cover"
            },
            "DP-2": {
                path: pics + "w4.png",
                fit: "cover"
            },
            "DP-3": {
                path: pics + "w1.png",
                fit: "cover"
            }
        };
        Daemon.state = s;
        ready = true;
    }
    Component.onDestruction: Daemon.state = saved

    function cmd(id, name, description, icon, guarded, section) {
        return {
            kind: "command",
            id: "cmd:" + id,
            name: name,
            description: description,
            icon: icon,
            cmd: {
                id: id,
                name: name,
                description: description,
                icon: icon,
                guarded: guarded,
                kind: section === "power" && id !== "power.lock" ? "run" : "shell",
                section: section
            }
        };
    }

    readonly property var commands: [cmd("dnd", "Do not disturb", "Popups only for critical notifications", "do_not_disturb_on", false, "spectra"), cmd("history", "Notification history", "Open the notification history", "notifications", false, "spectra"), cmd("mode.gaming", "Game mode", "Turn game mode on or off", "sports_esports", false, "spectra"), cmd("mode.sharing", "Sharing mode", "Hide private things as if sharing the screen", "visibility_off", false, "spectra"), cmd("screenshot", "Screenshot", "Pick an area or a window", "screenshot_region", false, "spectra"), cmd("record", "Record screen", "Start or stop a recording", "radio_button_checked", false, "spectra"), cmd("wallpapers", "Wallpapers", "Pick a wallpaper per monitor", "wallpaper", false, "spectra"), cmd("power.lock", "Lock", "Lock the screen", "lock", false, "power")]
    readonly property var power: [cmd("power.lock", "Lock", "Lock the screen", "lock", false, "power"), cmd("power.suspend", "Suspend", "Sleep, wake with a key", "bedtime", false, "power"), cmd("power.hibernate", "Hibernate", "Save to disk and power off", "ac_unit", true, "power"), cmd("power.logout", "Log out", "End the Hyprland session", "logout", true, "power"), cmd("power.reboot", "Reboot", "Restart the computer", "restart_alt", true, "power"), cmd("power.shutdown", "Shut down", "Power off", "power_settings_new", true, "power")]
    readonly property var calc: [
        {
            kind: "calc",
            id: "calc:1036800",
            name: "= 1036800",
            description: "1920*1080/2",
            value: "1036800"
        },
        {
            id: "calculator",
            name: "Calculator",
            comment: "Perform arithmetic, scientific or financial calculations",
            icon: FakeLauncher.appIcon("#eed49f")
        }
    ]
    readonly property var pictures: [
        {
            path: pics + "w1.png",
            rel: "ulrich.art/mountain-sketches.jpg"
        },
        {
            path: pics + "w2.png",
            rel: "nature/dunes at dusk.png"
        },
        {
            path: pics + "w3.png",
            rel: "city/harbour.png"
        },
        {
            path: pics + "w4.png",
            rel: "abstract/violet haze.png"
        },
        {
            path: pics + "w5.png",
            rel: "space/nebula.png"
        },
        {
            path: pics + "w6.png",
            rel: "nature/moss.png"
        },
        {
            path: pics + "w7.png",
            rel: "screenshots/desk.png"
        }
    ]
    readonly property var targets: ["", "DP-1", "DP-2", "DP-3"]

    Loader {
        active: page.ready
        sourceComponent: screens
    }

    Component {
        id: screens

        Column {
            spacing: Look.space.xl

            Grid {
                columns: 2
                spacing: Look.space.xl

                LauncherScreen {
                    label: "commands: \">\" (LX1), state at the end"
                    bar: false
                    screenHeight: 640
                    mode: "commands"
                    results: page.commands
                }
                LauncherScreen {
                    label: "power: Shut down counting down (LP3), Esc cancels"
                    bar: false
                    screenHeight: 640
                    mode: "commands"
                    results: page.power
                    pendingId: "power.shutdown"
                    leftS: 4
                    fraction: 0.72
                }
                LauncherScreen {
                    label: "calculator: inline in apps, Enter copies"
                    bar: false
                    screenHeight: 640
                    mode: "apps"
                    results: page.calc
                }
                LauncherScreen {
                    label: "commands, filled, field on top"
                    position: "top"
                    look: "filled"
                    bar: false
                    screenHeight: 640
                    mode: "commands"
                    results: page.power
                }
            }

            // The box is as wide as the picker below (1200).
            LauncherScreen {
                label: "wallpapers: \">wall \", the picker's strip with the monitor chips (LW1), target DP-2"
                bar: false
                screenWidth: 1200 + 2 * Look.radiusNormal + 2 * Look.space.xxl
                screenHeight: 480
                mode: "wallpapers"
                results: page.pictures
                targets: page.targets
                target: "DP-2"
            }
            LauncherScreen {
                label: "wallpapers, filled, field on top, target all"
                position: "top"
                look: "filled"
                bar: false
                screenWidth: 1200 + 2 * Look.radiusNormal + 2 * Look.space.xxl
                screenHeight: 480
                mode: "wallpapers"
                results: page.pictures
                targets: page.targets
                target: ""
            }
        }
    }
}
