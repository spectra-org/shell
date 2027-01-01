// The layout and the active pill's slide are ported from the Caelestia shell
// (modules/bar/components/workspaces/ActiveIndicator.qml and OccupiedBg.qml),
// (c) Caelestia contributors, GPL-3.0 like this project. Changed: no shape
// changes, no colouriser effect (the slots are drawn a second time in
// onPrimary inside the pill instead), merged backgrounds without their own
// animation.
pragma ComponentBehavior: Bound

import QtQuick
import Spectra.Contracts
import Spectra.Design
import Spectra.Design.Minimal
import "slots.js" as Slots
import "geometry.js" as Geometry

// The bar's workspaces (workspaces@1) in one pill: every slot
// Look.barWsSlot, Look.barWsGap apart. The active workspace sits on a
// primary pill that slides between slots (leading edge SpatialAnim,
// trailing edge Look.barWsTrail times as long). Special workspaces are
// glyphs (cfg.special): the open one on this monitor sits on a tertiary
// highlight and the active pill turns quiet meanwhile. A click focuses a
// slot or toggles a special workspace; the wheel moves the monitor on.
//   cfg:     the bar's [bar.workspaces] for this monitor:
//     look: "dots" | "numbers": a dot or the number, and one window
//           symbol row per window under it; "numbers-merged" | "dots-merged":
//           no symbols, runs of workspaces with windows share one background
//     only: "all" | "active": only this monitor's active workspace,
//           always its number (look's merged and dots aside)
//     windows, focused, max_windows: symbols or none, (only = "active") the
//           focused window's filled on the active pill, a "+N" row past the
//           cap (slots.js)
//     shown, per_monitor: which slots (slots.js); scroll: the wheel
//     special.place: "pill" (own pill under the workspaces) | "inline" (at
//           the end of the workspace pill, after a line) | "swap" (while one
//           is open, a tertiary pill over the shrunk, faded workspaces;
//           closed: one tertiary dot per special at the pill's end)
//     special.show: "all" | "open" (only the open one)
//     special.when: "open" (only while one is open here) | "always"; the
//           pill and the inline part grow and fade in and out
//     special.name, special.windows: the open one also shows its name
//           (upright) and its windows' symbols
//     special.icons: {name: glyph} over the built-in ones (slots.js)
//   monitor: the bar's monitor
//   popouts: the bar's popout state (unused)
//   shown:   a workspaces@1 state drawn instead of the live one (gallery)
//   span:    {from, to} slot indexes: the pill spans these slots and does
//            not move (the gallery's mid-slide frame); null = live
//   fakes:   {contract: scenario} instead of the router (gallery)
// Shared workspaces while sharing (privacy@1, [sharing.indicator] workspace_mark):
// "encase" (a red outline round the whole slot), "tint" (the slot in
// errorContainer), "dot" (a ring on its dot), "none".
Item {
    id: root

    required property var cfg
    property var popouts: null
    property string monitor: ""
    property var shown: null
    property var span: null
    property var fakes: null

    readonly property Workspaces ws: Workspaces {}
    readonly property var st: shown ?? ws.state

    readonly property var slots: Slots.shape(Slots.slots(st, monitor, cfg.shown ?? 5, cfg.per_monitor ?? 10), cfg)
    readonly property bool onlyActive: cfg.only === "active"
    readonly property string special: Slots.openSpecial(st, monitor)

    // {monitor, mark, ids, specials}: the shared workspaces here (privacy@1).
    readonly property Privacy privacy: Privacy {
        fake: root.fakes?.["privacy@1"] ?? ""
    }
    readonly property var marks: (privacy.state.marks ?? []).find(m => m.monitor === root.monitor) ?? ({
            mark: "none",
            ids: [],
            specials: []
        })
    readonly property string mark: marks.mark
    function isShared(slot: var): bool {
        return root.mark !== "none" && root.marks.ids.indexOf(slot.id) >= 0;
    }

    function focusSlot(slot: var): void {
        ws.focus(root.monitor, slot.id);
    }
    function toggle(name: string): void {
        ws.toggleSpecial(root.monitor, name);
    }

    readonly property var specialCfg: cfg.special ?? ({})
    readonly property string place: (specialCfg.place === "inline" || specialCfg.place === "swap") ? specialCfg.place : "pill"
    // [{name, open, glyph: {icon, letter}, symbols}], by name.
    readonly property var specials: {
        const icons = specialCfg.icons ?? {};
        return Slots.specials(st, special).filter(s => specialCfg.show !== "open" || s.name === special).map(s => ({
                    name: s.name,
                    open: s.name === special,
                    glyph: Slots.glyph(s.name, icons),
                    symbols: s.symbols ?? []
                }));
    }
    readonly property bool quiet: special !== ""
    readonly property bool swapped: place === "swap" && quiet && specials.length > 0
    // when = "open" (default, like Caelestia): nothing about specials shows
    // while none is open on this monitor; "always": whenever there are any.
    readonly property bool reveal: specials.length > 0 && (specialCfg.when === "always" || quiet)

    readonly property string look: {
        const l = cfg.look;
        return (l === "numbers" || l === "numbers-merged" || l === "dots-merged") ? l : "dots";
    }
    readonly property bool merged: !onlyActive && (look === "numbers-merged" || look === "dots-merged")
    readonly property bool numbers: onlyActive || look === "numbers" || look === "numbers-merged"

    // One {top, height} per slot, in the slot area's coordinates.
    readonly property var layout: Geometry.layout(slots, merged, {
        slot: Look.barWsSlot,
        row: Look.barWsRow,
        gap: Look.barWsGap
    })
    readonly property real areaHeight: layout.length > 0 ? layout[layout.length - 1].top + layout[layout.length - 1].height : Look.barWsSlot

    // Merged looks: [{top, height}] for each run of workspaces with windows.
    readonly property var runs: merged ? Geometry.runs(slots, layout) : []

    readonly property int activeIndex: slots.findIndex(s => s.active)

    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight

    // The wheel moves this monitor's workspace ([bar.workspaces] scroll).
    property real wheelRest: 0
    WheelHandler {
        enabled: root.cfg.scroll !== false
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const w = Slots.wheel(root.wheelRest, -event.angleDelta.y);
            root.wheelRest = w.rest;
            if (w.steps !== 0)
                root.ws.scroll(root.monitor, w.steps);
        }
    }

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter

        // The workspace pill, and swap's pill over it.
        Item {
            id: top
            anchors.horizontalCenter: parent.horizontalCenter
            width: main.width
            implicitHeight: root.swapped ? Math.max(main.height * Look.barWsSwapScale, over.height) : main.height

            Behavior on implicitHeight {
                enabled: root.place === "swap"
                SmallAnim {}
            }

            Pill {
                id: main
                anchors.horizontalCenter: parent.horizontalCenter
                padding: Look.barWsGap
                transformOrigin: Item.Top
                scale: root.swapped ? Look.barWsSwapScale : 1
                opacity: root.swapped ? Look.barWsSwapOpacity : 1

                Behavior on scale {
                    SpatialAnim {}
                }
                Behavior on opacity {
                    SmallAnim {}
                }

                Item {
                    id: area
                    width: Look.barWsSlot
                    height: root.areaHeight

                    // Merged looks: one tint per run of workspaces with windows.
                    Repeater {
                        model: root.runs

                        Rectangle {
                            required property var modelData
                            y: modelData.top
                            width: Look.barWsSlot
                            height: modelData.height
                            radius: Look.radiusFull
                            color: Look.surfaceColor("highest")
                        }
                    }

                    WsMarks {
                        bar: root
                    }

                    WsSlots {
                        bar: root
                    }

                    WsActivePill {
                        bar: root
                    }

                    WsMarks {
                        bar: root
                        over: true
                    }
                }

                WsInline {
                    bar: root
                }

                // swap, none open (only with when = "always"): one dot per
                // special workspace.
                Row {
                    visible: root.place === "swap" && !root.swapped && root.reveal
                    topPadding: Look.barWsGap
                    spacing: Look.barWsSpecialDot

                    Repeater {
                        model: root.specials

                        Rectangle {
                            width: Look.barWsSpecialDot
                            height: width
                            radius: Look.radiusFull
                            color: Theme.tertiary
                        }
                    }
                }
            }

            // swap, one open: slides down over the workspaces and fades in.
            Pill {
                id: over
                anchors.horizontalCenter: parent.horizontalCenter
                visible: opacity > 0
                y: root.swapped ? 0 : -Look.space.lg
                opacity: root.swapped ? 1 : 0
                padding: Look.barWsGap
                color: Theme.tertiaryContainer

                Behavior on y {
                    SpatialAnim {}
                }
                Behavior on opacity {
                    SmallAnim {}
                }

                WsSpecials {
                    bar: root
                    tone: Theme.onTertiaryContainer
                }
            }
        }

        // pill: the special workspaces in their own pill, space.sm under the
        // workspaces (inside, so nothing jumps); grows and fades in and out.
        Item {
            readonly property bool shown: root.place === "pill" && root.reveal
            anchors.horizontalCenter: parent.horizontalCenter
            visible: height > 0
            width: twin.width
            height: shown ? Look.space.sm + twin.height : 0
            opacity: shown ? 1 : 0
            clip: true

            Behavior on height {
                SmallAnim {}
            }
            Behavior on opacity {
                SmallAnim {}
            }

            Pill {
                id: twin
                y: Look.space.sm
                padding: Look.barWsGap

                WsSpecials {
                    bar: root
                }
            }
        }
    }
}
