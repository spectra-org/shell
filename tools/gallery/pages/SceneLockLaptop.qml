import QtQuick
import Quickshell
import "../shell/designs/minimal"
import "../shell/modules/wallpaper"

// The split lock on a laptop screen (168: the drawer smaller below
// `[look] compact_below`), with every entry the lock can show, steady
// cards first: clock, date and the password; weather, battery (time
// left), media, calendar, notifications (full, a count per app). Fake data only; the player, the
// notifications and the batteries stand in for a live session
// (LockView.fakes). LockLaptop (1536 × 960), LockLaptopSmall (1366 × 768).
Item {
    id: scene

    readonly property var galleryState: ({
            modes: ["locked"],
            lock: Object.assign({}, Fake.state("filled", "rubik").lock, {
                default: {
                    entries: ["clock", "date", "password", "weather", "battery", "media", "calendar", "notifications"],
                    background: "wallpaper",
                    color: "#1e2030",
                    blur: 32
                },
                privacy: {
                    media: "full",
                    weather: "full",
                    calendar: "full",
                    notifications: "full",
                    battery: "full"
                }
            })
        })
    width: 1536
    height: 960

    FakePlayer {
        id: player
        trackArtUrl: "file://" + Quickshell.shellDir + "/icons/covers/c2.png"
    }

    SceneWallpaper {
        id: wp
        anchors.fill: parent
    }

    LockView {
        id: view
        anchors.fill: parent
        screenName: "eDP-1"
        fakes: ({
                player: player,
                notifications: [
                    {
                        app: "Signal",
                        time: 1
                    },
                    {
                        app: "Signal",
                        time: 1
                    },
                    {
                        app: "Signal",
                        time: 1
                    },
                    {
                        app: "Thunderbird",
                        time: 1
                    },
                    {
                        app: "Thunderbird",
                        time: 1
                    },
                    {
                        app: "Nextcloud",
                        time: 1
                    }
                ],
                batteries: [
                    {
                        kind: "laptop",
                        name: "",
                        level: 0.82,
                        charging: false,
                        glyph: "battery_5_bar",
                        time: 11520
                    },
                    {
                        kind: "mouse",
                        name: "MX Master 3S",
                        level: 0.64,
                        charging: false
                    },
                    {
                        kind: "headset",
                        name: "WH-1000XM5",
                        level: 0.12,
                        charging: false
                    }
                ]
            })
        Component.onCompleted: view.showFull()
    }

    Component.onCompleted: wp.grabToImage(r => {
        const path = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/scene-wallpaper-laptop.png";
        r.saveToFile(path);
        Wallpaper.current = {
            "eDP-1": {
                path: path,
                fit: "cover",
                present: true
            }
        };
    })
}
