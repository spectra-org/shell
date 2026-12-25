import QtQuick
import "../../../core"
import "../../../modules/displays"
import "../../../modules/displays/draft.js" as Draft
import ".."
import "../blocks"

// The selected monitor's options (182 DS1) in two groups: the picture (on,
// resolution, refresh, scale, rotation) and the rest (mirror, VRR, 10-bit,
// position, main). Edits go to the draft; Apply sends it.
Row {
    id: root

    readonly property string conn: Displays.selected
    readonly property var s: Displays.setting(conn) ?? {
        output: "",
        enabled: false,
        mode: {
            width: 0,
            height: 0,
            refresh: 0
        },
        x: 0,
        y: 0,
        scale: 1,
        transform: 0,
        mirror: null,
        vrr: "off",
        ten_bit: false
    }
    readonly property var out: Displays.output(conn)
    readonly property var logical: Draft.logical(s)
    readonly property real half: (width - spacing) / 2
    readonly property var scales: {
        const v = [1, 1.25, 1.5, 1.75, 2];
        if (!v.some(x => Math.abs(x - s.scale) < 0.005))
            v.push(s.scale);
        return v.sort((a, b) => a - b).map(x => ({
                    text: Math.round(x * 100) + " %",
                    value: x
                }));
    }
    readonly property var mainFrom: Displays.info.main_from ?? "largest"

    spacing: Look.space.sm
    width: parent?.width ?? 0
    enabled: Displays.trying === null

    function set(field: string, value: var): void {
        Displays.set(conn, field, value);
    }

    Rectangle {
        width: root.half
        height: picture.height
        radius: Look.radiusNormal
        color: Theme.surfaceContainerHigh

        Column {
            id: picture
            width: parent.width

            DisplayRow {
                label: "Use this display"
                Switch {
                    checked: root.s.enabled
                    accessibleName: "Use this display"
                    onToggled: root.set("enabled", !root.s.enabled)
                }
            }
            DisplayRow {
                label: "Resolution"
                DisplayChoice {
                    up: true
                    options: Draft.modes(root.out).map(m => ({
                                text: m.width + " × " + m.height,
                                value: m.width + "x" + m.height
                            }))
                    value: root.s.mode.width + "x" + root.s.mode.height
                    onPicked: v => {
                        const [w, h] = v.split("x").map(Number);
                        root.set("mode", {
                            width: w,
                            height: h,
                            refresh: Draft.rates(root.out, w, h)[0] ?? 60
                        });
                    }
                }
            }
            DisplayRow {
                label: "Refresh rate"
                DisplayChoice {
                    up: true
                    options: Draft.rates(root.out, root.s.mode.width, root.s.mode.height).map(r => ({
                                text: Math.round(r) + " Hz",
                                value: r
                            }))
                    value: Draft.nearest(Draft.rates(root.out, root.s.mode.width, root.s.mode.height), root.s.mode.refresh)
                    none: Math.round(root.s.mode.refresh) + " Hz"
                    onPicked: v => root.set("mode", Object.assign({}, root.s.mode, {
                            refresh: v
                        }))
                }
            }
            DisplayRow {
                label: "Scale"
                sub: root.logical[0] + " × " + root.logical[1] + " logical"
                DisplayChoice {
                    up: true
                    options: root.scales
                    value: root.s.scale
                    onPicked: v => root.set("scale", v)
                }
            }
            DisplayRow {
                label: "Rotation"
                Segmented {
                    interactive: true
                    options: ["0°", "90°", "180°", "270°"].map(t => ({
                                icon: "",
                                text: t
                            }))
                    current: root.s.transform
                    onPicked: i => root.set("transform", i)
                }
            }
        }
    }
    Rectangle {
        width: root.half
        height: behaviour.height
        radius: Look.radiusNormal
        color: Theme.surfaceContainerHigh

        Column {
            id: behaviour
            width: parent.width

            DisplayRow {
                label: "Mirror"
                sub: "show another display's picture"
                DisplayChoice {
                    icon: "content_copy"
                    up: true
                    options: [
                        {
                            text: "Nothing",
                            value: null
                        }
                    ].concat(Displays.outputs.filter(o => o.now.output !== root.conn).map(o => ({
                                text: o.number + " " + Draft.name(o),
                                value: o.now.output
                            })))
                    value: root.s.mirror ?? null
                    onPicked: v => root.set("mirror", v)
                }
            }
            DisplayRow {
                label: "Variable refresh"
                sub: "VRR · games and video"
                Segmented {
                    interactive: true
                    options: ["Off", "On", "Fullscreen"].map(t => ({
                                icon: "",
                                text: t
                            }))
                    current: ["off", "on", "fullscreen"].indexOf(root.s.vrr)
                    onPicked: i => root.set("vrr", ["off", "on", "fullscreen"][i])
                }
            }
            DisplayRow {
                label: "10-bit colour"
                Switch {
                    checked: root.s.ten_bit
                    accessibleName: "10-bit colour"
                    onToggled: root.set("ten_bit", !root.s.ten_bit)
                }
            }
            DisplayRow {
                label: "Position"
                sub: "drag on the map, or type"
                DisplayNumber {
                    prefix: "x"
                    value: root.s.x
                    onEdited: v => root.set("x", v)
                }
                DisplayNumber {
                    prefix: "y"
                    value: root.s.y
                    onEdited: v => root.set("y", v)
                }
            }
            DisplayRow {
                label: "Main monitor"
                sub: root.out?.main ? (root.mainFrom === "page" ? "set here, over [monitors] main" : root.mainFrom === "config" ? "from [monitors] main" : "the largest") : "the bar's and widgets' main"
                Switch {
                    checked: root.out?.main === true
                    accessibleName: "Main monitor"
                    // Off goes back to the config's choice.
                    onToggled: Displays.setMain(root.out?.main === true ? null : root.conn)
                }
            }
        }
    }
}
