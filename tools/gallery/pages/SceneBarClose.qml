import QtQuick
import "../shell/designs/minimal"
import "../shell/modules/bar"

// Close-ups of the bar on the hero desk (the docs site, 147): one per value
// of the tray's tint and look, the workspaces' look and special place, the
// volume look and when the privacy chips show; the part of the bar the
// setting changes with the desktop beside it, 16:9 (SceneCase crop), tight
// round the bar's group, so the change fills a good part of the picture; no
// window, so nothing is cut at a crop's edge. The
// tray's looks with two groups (the chat apps, unnamed so the "tray" entry
// shows them, and the rest), where they differ.
Page {
    id: page

    readonly property var upper: ({
            x: 0,
            y: 0,
            w: 576,
            h: 324
        })
    readonly property var trayArea: ({
            x: 0,
            y: 612,
            w: 544,
            h: 306
        })
    readonly property var lower: ({
            x: 0,
            y: 830,
            w: 448,
            h: 252
        })
    readonly property var entries: ["workspaces", "spacer", "tray", "weather", "clock", "audio", "modes"]
    // The lower close-ups without the tray: it would stand cut at their top.
    readonly property var lowerEntries: ["workspaces", "spacer", "weather", "clock", "audio", "modes"]
    readonly property var idle: ({
            micApps: [],
            micBlocked: false,
            cameraApps: [],
            shareShown: false
        })

    function part(key, over) {
        const o = {};
        o[key] = Object.assign({}, BarConfig.builtinDefault[key], over);
        return o;
    }
    function tint(v) {
        return {
            label: "tint " + v,
            crop: trayArea,
            bar: part("tray", {
                tint: v
            })
        };
    }
    function trayLook(v) {
        return {
            label: "tray " + v,
            crop: trayArea,
            bar: part("tray", {
                look: v,
                groups: [
                    {
                        items: ["signal", "element", "vesktop", "zapzap", "teams"]
                    }
                ]
            })
        };
    }
    function workspaces(v) {
        return {
            label: "workspaces " + v,
            crop: upper,
            bar: part("workspaces", {
                look: v
            })
        };
    }
    // An open special workspace ("chat"): where it shows.
    function special(v) {
        return {
            label: "special " + v,
            crop: upper,
            special: "chat",
            bar: part("workspaces", {
                special: Object.assign({}, BarConfig.builtinDefault.workspaces.special, {
                    place: v
                })
            })
        };
    }
    function audio(v) {
        return {
            label: "audio " + v,
            crop: lower,
            bar: Object.assign({
                entries: page.lowerEntries
            }, part("audio", {
                look: v
            }))
        };
    }
    function privacy(v, fake) {
        return {
            label: "privacy " + v,
            crop: lower,
            fake: Object.assign({}, idle, fake),
            bar: {
                entries: ["workspaces", "spacer", "privacy", "clock", "audio", "modes"],
                privacy: {
                    show: v
                }
            }
        };
    }

    readonly property var cases: ["spread", "accent", "primary", "shade", "none"].map(tint).concat(["pills", "divider"].map(trayLook), ["dots", "numbers", "dots-merged", "numbers-merged"].map(workspaces), ["pill", "inline", "swap"].map(special), ["ring", "output", "outputs", "bar", "volume"].map(audio), [privacy("used", {
            micApps: ["Vesktop"]
        }), privacy("always", {})])

    // One monitor per case, each with the desk's workspaces and the case's
    // open special workspace.
    readonly property var wsState: FakeWorkspaces.on(cases.map((c, k) => ({
                name: "case-" + k,
                special: c.special ?? ""
            })))
    Component.onCompleted: FakeTray.pin(FakeTray.state("yours"))
    Component.onDestruction: FakeTray.pin(null)

    Grid {
        columns: 4
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            SceneCase {
                id: c
                required property var modelData
                required property int index
                label: modelData.label
                crop: modelData.crop

                SceneDesk {
                    monitor: "case-" + c.index
                    workspaces: page.wsState
                    bar: Object.assign({
                        entries: page.entries
                    }, c.modelData.bar)
                    privacyFake: c.modelData.fake ?? null
                }
            }
        }
    }
}
