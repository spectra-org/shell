import QtQuick
import "../shell/designs/minimal"
import "../shell/modules/bar"

// Close-ups of the bar on the hero desk (the docs site, 147): one per value
// of the tray tint, the workspaces look, the volume look and when the
// privacy chips show; the top or the bottom of the bar with the desktop
// beside it, 16:9, grabbed 1920 px wide (SceneCase crop).
Page {
    id: page

    readonly property var upper: ({
            x: 0,
            y: 0,
            w: 960,
            h: 540
        })
    readonly property var lower: ({
            x: 0,
            y: 540,
            w: 960,
            h: 540
        })
    readonly property var entries: ["workspaces", "spacer", "tray", "weather", "clock", "audio", "modes"]
    readonly property var idle: ({
            micApps: [],
            micBlocked: false,
            cameraApps: [],
            shareShown: false
        })

    function tint(v) {
        return {
            label: "tint " + v,
            crop: lower,
            bar: {
                tray: Object.assign({}, BarConfig.builtinDefault.tray, {
                    tint: v
                })
            }
        };
    }
    function workspaces(v) {
        return {
            label: "workspaces " + v,
            crop: upper,
            bar: {
                workspaces: Object.assign({}, BarConfig.builtinDefault.workspaces, {
                    look: v
                })
            }
        };
    }
    function audio(v) {
        return {
            label: "audio " + v,
            crop: lower,
            bar: {
                audio: Object.assign({}, BarConfig.builtinDefault.audio, {
                    look: v
                })
            }
        };
    }
    function privacy(v, fake) {
        return {
            label: "privacy " + v,
            crop: lower,
            fake: Object.assign({}, idle, fake),
            bar: {
                entries: ["workspaces", "spacer", "tray", "privacy", "clock", "audio", "modes"],
                privacy: {
                    show: v
                }
            }
        };
    }

    readonly property var cases: ["spread", "accent", "primary", "shade", "none"].map(tint).concat(["dots", "numbers", "dots-merged", "numbers-merged"].map(workspaces), ["ring", "output", "outputs", "bar", "volume"].map(audio), [privacy("used", {
            micApps: ["Vesktop"]
        }), privacy("always", {})])

    Grid {
        columns: 3
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            SceneCase {
                id: c
                required property var modelData
                label: modelData.label
                crop: modelData.crop

                SceneDesktop {
                    bar: Object.assign({
                        entries: page.entries
                    }, c.modelData.bar)
                    trayItems: FakeTray.yours
                    privacyFake: c.modelData.fake ?? null
                }
            }
        }
    }
}
