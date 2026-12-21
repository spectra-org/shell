// The layout and the active pill's slide are ported from the Caelestia shell
// (modules/bar/components/workspaces/ActiveIndicator.qml and OccupiedBg.qml),
// (c) Caelestia contributors, GPL-3.0 like this project. Changed: no shape
// changes, no colouriser effect (the slots are drawn a second time in
// onPrimary inside the pill instead), merged backgrounds without their own
// animation.
pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/bar"
import "../../modules/bar/wsShape.js" as WsShape
import "../../modules/sharing"
import "blocks"

// Workspaces in one pill: every slot Look.barWsSlot, Look.barWsGap apart.
// The active workspace sits on a primary pill that slides between slots
// (leading edge SpatialAnim, trailing edge Look.barWsTrail times as long).
// Special workspaces are glyphs (cfg.special): the open one on this monitor
// sits on a tertiary highlight and the active pill turns quiet meanwhile.
//   look: (cfg.look) "dots" | "numbers": a dot or the number, and one window
//         symbol row per window under it; "numbers-merged" | "dots-merged":
//         no symbols, runs of workspaces with windows share one background
//   only: (cfg.only) "all" | "active": only this monitor's active workspace,
//         always its number (look's merged and dots aside)
//   windows, focused, max_windows: symbols or none, (only = "active") the focused window's
//         filled on the active pill, a "+N" row past the cap (wsShape.js)
//   monitorName, cfg: the bar's monitor and its workspaces config
//   special.place: "pill" (own pill under the workspaces) | "inline" (at the
//         end of the workspace pill, after a line) | "swap" (while one is
//         open, a tertiary pill over the shrunk, faded workspaces; closed:
//         one tertiary dot per special at the pill's end)
//   special.show: "all" | "open" (only the open one)
//   special.when: "open" (only while one is open here) | "always"; the
//         pill and the inline part grow and fade in and out
//   special.name, special.windows: the open one also shows its name
//         (upright) and its windows' symbols
//   special.icons: {name: glyph} over Specials' built-in ones
//   slotsOverride, specialOverride, specialsOverride: shown instead of the
//                live workspaces, the open special and the list of specials
//                ([{name, symbols}]) when set (null = live), e.g. by the gallery
//   sharedOverride: shared workspace names (null = live)
//   spanOverride: {from, to} slot indexes: the pill spans these slots and
//                does not move (the gallery's mid-slide frame); null = live
Item {
    id: root

    required property string monitorName
    required property var cfg
    property var slotsOverride: null
    property var specialOverride: null
    property var specialsOverride: null
    property var spanOverride: null
    readonly property var slots: WsShape.shape(slotsOverride ?? ws.slots, cfg)
    readonly property bool onlyActive: cfg.only === "active"
    readonly property string special: specialOverride ?? ws.special
    // Shared workspaces on this monitor ([sharing.indicator] workspace_mark):
    // {ids, specials} (null = live) and the mark: "encase" (a red outline
    // round the whole slot), "tint" (the slot in errorContainer), "dot" (a
    // ring on its dot), "none".
    property var marksOverride: null
    property string markOverride: ""
    readonly property var marks: marksOverride ?? Sharing.marksOn(root.monitorName)
    readonly property string mark: markOverride || Sharing.workspaceMark
    function isShared(slot: var): bool {
        return root.mark !== "none" && root.marks.ids.indexOf(slot.id) >= 0;
    }

    readonly property var specialCfg: cfg.special ?? ({})
    readonly property string place: (specialCfg.place === "inline" || specialCfg.place === "swap") ? specialCfg.place : "pill"
    // [{name, open, glyph: {icon, letter}, symbols}], by name.
    readonly property var specials: {
        const icons = specialCfg.icons ?? {};
        let list = specialsOverride ?? ws.specials;
        if (special !== "" && !list.some(s => s.name === special))
            list = list.concat([
                {
                    name: special,
                    symbols: []
                }
            ]).sort((a, b) => a.name < b.name ? -1 : a.name > b.name ? 1 : 0);
        return list.filter(s => specialCfg.show !== "open" || s.name === special).map(s => ({
                    name: s.name,
                    open: s.name === special,
                    glyph: Specials.glyph(s.name, icons),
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
    readonly property var layout: {
        const out = [];
        let y = 0;
        for (const s of slots) {
            const rows = merged ? 0 : (s.symbols ?? []).length + (s.more > 0 ? 1 : 0);
            const h = Look.barWsSlot + rows * Look.barWsRow;
            out.push({
                top: y,
                height: h
            });
            y += h + Look.barWsGap;
        }
        return out;
    }
    readonly property real areaHeight: layout.length > 0 ? layout[layout.length - 1].top + layout[layout.length - 1].height : Look.barWsSlot

    // Merged looks: [{top, height}] for each run of workspaces with windows.
    readonly property var runs: {
        if (!merged)
            return [];
        const out = [];
        let start = -1;
        for (let i = 0; i <= slots.length; i++) {
            const used = i < slots.length && slots[i].occupied;
            if (used && start < 0)
                start = i;
            if (!used && start >= 0) {
                const end = layout[i - 1];
                out.push({
                    top: layout[start].top,
                    height: end.top + end.height - layout[start].top
                });
                start = -1;
            }
        }
        return out;
    }

    readonly property int activeIndex: slots.findIndex(s => s.active)

    implicitWidth: column.implicitWidth
    implicitHeight: column.implicitHeight

    readonly property alias workspaces: ws

    Workspaces {
        id: ws
        monitorName: root.monitorName
        shown: root.cfg.shown
        perMonitor: root.cfg.per_monitor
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

                    // "tint": a shared workspace's slot tinted red.
                    Repeater {
                        model: root.mark === "tint" ? root.slots : []

                        Rectangle {
                            required property var modelData
                            required property int index
                            visible: root.isShared(modelData)
                            y: root.layout[index]?.top ?? 0
                            width: Look.barWsSlot
                            height: root.layout[index]?.height ?? Look.barWsSlot
                            radius: Look.radiusFull
                            color: Qt.alpha(Theme.error, Look.sharingTint)
                        }
                    }

                    BarWsSlots {
                        bar: root
                    }

                    // The active pill: start and end edges animate on their own.
                    Item {
                        id: pill

                        property real start: 0
                        property real end: 0
                        property bool placed: false
                        property real toStart: 0
                        property real toEnd: 0

                        readonly property var target: {
                            const span = root.spanOverride;
                            const a = span ? root.layout[span.from] : root.layout[root.activeIndex];
                            const b = span ? root.layout[span.to] : a;
                            return a && b ? {
                                start: a.top,
                                end: b.top + b.height
                            } : null;
                        }

                        function slide() {
                            const t = target;
                            if (t === null)
                                return;
                            // A state push with the same layout keeps a running slide.
                            if (placed && !root.spanOverride && t.start === toStart && t.end === toEnd)
                                return;
                            toStart = t.start;
                            toEnd = t.end;
                            leadAnim.stop();
                            trailAnim.stop();
                            if (!placed || root.spanOverride) {
                                start = t.start;
                                end = t.end;
                                placed = true;
                                return;
                            }
                            // Moving up, the start edge leads; down, the end edge.
                            const up = t.start < start;
                            leadAnim.property = up ? "start" : "end";
                            leadAnim.to = up ? t.start : t.end;
                            trailAnim.property = up ? "end" : "start";
                            trailAnim.to = up ? t.end : t.start;
                            leadAnim.start();
                            trailAnim.start();
                        }

                        onTargetChanged: slide()
                        Component.onCompleted: slide()

                        visible: target !== null
                        y: start
                        width: Look.barWsSlot
                        height: Math.max(0, end - start)
                        clip: true

                        SpatialAnim {
                            id: leadAnim
                            target: pill
                        }
                        SpatialAnim {
                            id: trailAnim
                            target: pill
                            duration: leadAnim.duration * Look.barWsTrail
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Look.radiusFull
                            color: root.quiet ? Look.surfaceColor("highest") : Theme.primary

                            Behavior on color {
                                SmallColorAnim {}
                            }
                        }

                        BarWsSlots {
                            bar: root
                            y: -pill.start
                            inverted: true
                        }
                    }

                    // "encase" / "dot", over the active pill too: a red
                    // outline round the whole slot (its symbols included),
                    // or a ring on its dot; "tint" over the active pill: an outline.
                    Repeater {
                        model: root.mark === "none" ? [] : root.slots

                        Item {
                            id: mk
                            required property var modelData
                            required property int index
                            readonly property bool active: modelData.active
                            visible: root.isShared(modelData) && (root.mark !== "tint" || active)
                            y: root.layout[index]?.top ?? 0
                            width: Look.barWsSlot
                            height: root.layout[index]?.height ?? Look.barWsSlot

                            Rectangle {
                                visible: root.mark !== "dot"
                                anchors.fill: parent
                                radius: Look.radiusFull
                                color: "transparent"
                                border.width: Look.stroke.ring
                                border.color: Theme.error
                            }
                            Rectangle {
                                visible: root.mark === "dot"
                                readonly property real size: Look.barWsSlot - 2 * Look.stroke.hairline
                                x: (Look.barWsSlot - size) / 2
                                y: (Look.barWsSlot - size) / 2
                                width: size
                                height: size
                                radius: Look.radiusFull
                                color: "transparent"
                                border.width: Look.stroke.ring
                                border.color: Theme.error
                            }
                        }
                    }
                }

                // inline: a line, then the special workspaces; grows and
                // fades in and out (its gap to the slots is inside it, so
                // nothing jumps).
                Item {
                    readonly property bool shown: root.place === "inline" && root.reveal
                    visible: height > 0
                    width: Look.barWsSlot
                    height: shown ? inlineColumn.implicitHeight : 0
                    opacity: shown ? 1 : 0
                    clip: true

                    Behavior on height {
                        SmallAnim {}
                    }
                    Behavior on opacity {
                        SmallAnim {}
                    }

                    Column {
                        id: inlineColumn
                        width: parent.width
                        topPadding: Look.barWsGap
                        spacing: Look.barWsGap

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Look.barWsDivider
                            height: Look.stroke.hairline
                            color: Theme.outline
                        }

                        BarWsSpecials {
                            bar: root
                        }
                    }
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

                BarWsSpecials {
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

                BarWsSpecials {
                    bar: root
                }
            }
        }
    }
}
