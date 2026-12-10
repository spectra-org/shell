pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/media"
import "../../modules/calendar"
import "calendar"
import "blocks"
import "motion"
import "home"
import "weather"

// A dock of desktop widgets on one screen edge, without the window
// (WidgetDock is the window; the gallery shows this in a fake screen). One
// surface in the bar's colour joined to the edge, the docked widgets'
// sections in it top to bottom, set apart by `separate`. "panel": full
// height, fillets into the screen at the top and the bottom. "card": only
// as tall as its sections, joined to the edge and the screen top (or
// bottom). Any section set to "panel" makes the column a panel, and so do
// cards from both a top and a bottom corner or cards that nearly fill the
// height; a card joins the top when its first section sits at a top corner. In a panel,
// sections from bottom corners sit at the bottom. Sections that don't fit
// the height (from the last one up) are left out: `fitting` says which are
// in. Outlined (Look.barFloating): a rounded island Look.barMargin off the
// edges, as the bar.
//
// `separate`: "spaced" (a frame of Look.dockFrame round the sections and the
// same gap between two, a hairline centred in each gap), "hairline" (no
// frame, a hairline in the middle of each gap) or "cards" ("spaced" with a
// lighter card behind each section).
//
// In a panel the calendar section takes the height the others leave (its
// `height`, when set, caps it); it counts with its usual height when
// deciding what fits.
//
// On the bar's edge (`merged`): flush, the dock starts at the bar's outer
// side and `inset` px of its surface reach back under the bar (one shape,
// no seam). Floating: it sits one gap beside the floating bar.
//
// It slides out of the edge with SideDrawer's motion, the content riding
// with the outer side.
//   edge:     "left" | "right"
//   sections: Dock.column() entries [{group, look, top, size}]; `props`
//             (gallery only) sets those properties on the section's widget
//   shown:    open (animates)
//   merged:   on the bar's edge
//   inset:    px drawn under the bar (merged and flush)
//   fillets:  concave fillets (false: square corners)
//   separate: "spaced" | "hairline" | "cards"
//   calendarView: the docked calendar's view (default: Calendar's)
//   screenName, mediaPlayer, mediaPlayers, dpr: passed to the sections
//   (read) dockWidth, fitting, look, atTop, join, box, progress, zoneWidth
Item {
    id: root

    property string edge: "right"
    property var sections: []
    property bool shown: true
    property bool merged: false
    property real inset: 0
    property bool fillets: true
    property string separate: "spaced"
    property string calendarView: Calendar.collapsedView
    property string screenName: ""
    property var mediaPlayer: Media.active
    property var mediaPlayers: Media.players
    property real dpr: 1

    readonly property bool atLeft: edge === "left"
    readonly property bool floating: Look.barFloating
    readonly property real margin: floating ? Look.barMargin : 0
    // Space between the window's screen side and the dock, and after it.
    readonly property real lead: floating ? (merged ? 0 : margin) : inset
    readonly property real trail: floating ? margin : 0
    readonly property real fillet: Look.barFillet

    // The widest section's configured width: the sections' width, the dock
    // the frame wider (sections look as they do floating).
    readonly property real sectionWidth: {
        let w = 0;
        for (const s of sections)
            w = Math.max(w, s.group === "calendar" ? (CalendarLook.width[s.size] ?? CalendarLook.width.m) : s.group === "weather" ? WeatherLook.cardWidth(s.size ?? 360) : (s.size ?? 360));
        return w;
    }
    readonly property real dockWidth: sectionWidth + 2 * frame
    // The reserved width beside the edge (or beside the bar), at full size.
    readonly property real zoneWidth: (floating ? lead + trail : 0) + dockWidth

    // Separation: the frame round the sections and the gap between two.
    readonly property bool hairlines: separate === "hairline"
    readonly property bool cards: separate === "cards"
    readonly property bool spaced: !hairlines && !cards
    readonly property real frame: hairlines ? 0 : Look.dockFrame
    readonly property real gap: hairlines ? Look.dockGap : Look.dockFrame

    // group -> its section's height (reported by the sections; the
    // filling agenda reports its usual height).
    property var heights: ({})
    readonly property real usable: height - 2 * margin
    // The sections that fit, in order, and the height they take (frame
    // included).
    readonly property var fit: {
        let used = 2 * frame;
        const list = [];
        for (const s of sections) {
            const h = heights[s.group];
            if (h === undefined)
                continue;
            const add = (list.length > 0 ? gap : 0) + h;
            // No height yet (the window is not configured): no verdict.
            if (used + add > usable && root.height > 0)
                break;
            used += add;
            list.push(s);
        }
        return {
            list: list,
            used: list.length > 0 ? used : 0
        };
    }
    readonly property var fitting: fit.list.map(s => s.group)
    // A card joins one edge only while it can: one holding sections from a
    // top and a bottom corner, or one that would end within two fillets of
    // the far edge, is a panel (no fillet-sized gap left, as 065).
    readonly property bool spans: fit.list.some(s => s.top) && fit.list.some(s => !s.top)
    readonly property bool nearlyFull: root.height > 0 && fit.list.length > 0 && fit.used > usable - 2 * fillet
    readonly property string look: fit.list.some(s => s.look === "panel") || spans || nearlyFull ? "panel" : "card"
    readonly property bool atTop: fit.list.length === 0 || fit.list[0].top
    readonly property bool panel: look === "panel"
    // Which of the bar's fillets the dock takes over (merged).
    readonly property string join: _progress <= 0 || fit.list.length === 0 ? "" : panel ? "both" : atTop ? "top" : "bottom"

    // Its height: what the others leave (never less than its usual
    // height), or its configured `height`.
    readonly property var fillSection: {
        if (!panel)
            return null;
        return fit.list.find(s => s.group === "calendar") ?? null;
    }
    readonly property real fillHeight: {
        const s = fillSection;
        if (s === null)
            return 0;
        const own = heights[s.group] ?? 0;
        if ((s.height ?? 0) > 0)
            return own;
        return Math.max(own, usable - fit.used + own);
    }
    function heightOf(s: var): real {
        return fillSection !== null && s.group === fillSection.group ? fillHeight : (heights[s.group] ?? 0);
    }

    // Section tops in the column, and the hairlines between neighbours.
    readonly property var layoutYs: {
        const ys = {};
        const lines = [];
        const list = fit.list;
        const tops = panel ? list.filter(s => s.top) : list;
        const bottoms = panel ? list.filter(s => !s.top) : [];
        let y = frame;
        for (let i = 0; i < tops.length; i++) {
            if (i > 0) {
                lines.push(y + gap / 2);
                y += gap;
            }
            ys[tops[i].group] = y;
            y += heightOf(tops[i]);
        }
        const topEnd = y;
        y = panel ? usable - frame : y;
        for (let i = bottoms.length - 1; i >= 0; i--) {
            if (i < bottoms.length - 1) {
                y -= gap;
                lines.push(y + gap / 2);
            }
            y -= heightOf(bottoms[i]);
            ys[bottoms[i].group] = y;
        }
        // Between the top and the bottom sections: "spaced" always draws
        // a line above the bottom ones (centred in their gap); "hairline"
        // only where a filling section meets them one gap apart.
        if (tops.length > 0 && bottoms.length > 0) {
            if (spaced)
                lines.push(y - gap / 2);
            else if (y - topEnd <= gap + 0.5)
                lines.push(topEnd + gap / 2);
        }
        return {
            ys: ys,
            lines: lines
        };
    }

    readonly property Item box: body
    readonly property real progress: _progress

    implicitWidth: lead + dockWidth + trail + (floating ? 0 : fillet)

    property real _progress: 0
    onShownChanged: {
        (shown ? shrink : grow).stop();
        (shown ? grow : shrink).start();
    }
    Component.onCompleted: {
        if (shown)
            grow.start();
    }
    SpatialAnim {
        id: grow
        target: root
        property: "_progress"
        to: 1
    }
    SmallAnim {
        id: shrink
        target: root
        property: "_progress"
        to: 0
    }

    // The drawn part, measured from the screen side.
    readonly property real bodyW: Math.max(0, Math.min(1, _progress)) * dockWidth
    readonly property real bodyH: panel ? usable : fit.used
    readonly property real bodyY: panel || atTop ? margin : height - margin - bodyH

    function xOf(x: real, w: real): real {
        return atLeft ? x : width - x - w;
    }

    // Corner kinds for the left edge, mirrored for the right.
    function corner(which: string): string {
        const left = {
            panel: {
                tl: "square",
                bl: "square",
                tr: "right",
                br: "right"
            },
            top: {
                tl: "square",
                tr: "right",
                br: "round",
                bl: "down"
            },
            bottom: {
                bl: "square",
                br: "right",
                tr: "round",
                tl: "up"
            }
        }[panel ? "panel" : atTop ? "top" : "bottom"];
        const mirror = {
            tl: "tr",
            tr: "tl",
            bl: "br",
            br: "bl"
        };
        let k = left[atLeft ? which : mirror[which]];
        if (!atLeft && k === "right")
            k = "left";
        if (!fillets && k !== "round")
            k = "square";
        return k;
    }

    // Flush: one shape joined to the edge (or the bar), and the strip under
    // the bar.
    Rectangle {
        visible: !root.floating && root.inset > 0 && root.bodyW > 0
        x: root.xOf(0, width)
        y: root.bodyY
        width: root.inset
        height: root.bodyH
        color: Look.surfaceColor(Look.barLevel)
    }

    JoinedShape {
        visible: !root.floating && root.bodyW > 0
        width: root.width
        height: root.height
        bx: root.xOf(root.lead, root.bodyW)
        by: root.bodyY
        bw: root.bodyW
        bh: root.bodyH
        radius: Look.dockRadius
        fillet: root.fillet
        color: Look.surfaceColor(Look.barLevel)
        tl: root.corner("tl")
        tr: root.corner("tr")
        br: root.corner("br")
        bl: root.corner("bl")
    }

    // Floating: a rounded island like the bar.
    Surface {
        visible: root.floating && root.bodyW > 0
        x: root.xOf(root.lead, root.bodyW)
        y: root.bodyY
        width: root.bodyW
        height: root.bodyH
        level: Look.barLevel
        radius: Math.min(Look.dockRadius, width / 2)
    }

    // The box: the content's clip and the input region. The content keeps
    // to its outer side, so it rides in with the outer edge.
    Item {
        id: body
        visible: width > 0
        clip: true
        x: root.xOf(root.lead, width)
        y: root.bodyY
        width: root.bodyW
        height: root.bodyH

        Item {
            id: slot
            x: root.atLeft ? body.width - width : 0
            width: root.dockWidth
            height: root.bodyH

            Repeater {
                model: root.cards ? [] : root.layoutYs.lines

                // "hairline": inset by the padding; "spaced": by the frame,
                // so it lines up with the sections' edges.
                Rectangle {
                    required property real modelData
                    readonly property real side: root.spaced ? root.frame : Look.padding
                    x: side
                    y: modelData - height / 2
                    width: slot.width - 2 * side
                    height: Look.stroke.hairline
                    color: Theme.outlineVariant
                }
            }

            // Every section, in or not (not: hidden): a section's height
            // is known before it is placed, so leaving one out never
            // changes what fits.
            Repeater {
                model: root.sections

                Item {
                    id: section
                    required property var modelData
                    readonly property string group: modelData.group
                    readonly property bool placed: root.fitting.includes(group)

                    // The calendar reports its usual height (also while its
                    // view fills the dock).
                    readonly property bool filling: root.fillSection !== null && root.fillSection.group === group
                    readonly property real usual: group === "calendar" ? ((modelData.height ?? 0) > 0 ? modelData.height : (CalendarLook.height[modelData.size] ?? CalendarLook.height.m)) : height

                    visible: placed
                    x: root.frame
                    y: root.layoutYs.ys[group] ?? 0
                    width: root.sectionWidth
                    height: loader.item?.height ?? 0
                    onUsualChanged: root.report(group, usual)
                    Component.onCompleted: root.report(group, usual)
                    Component.onDestruction: root.report(group, undefined)

                    // "cards": the lighter card behind the section.
                    Rectangle {
                        visible: root.cards
                        anchors.fill: parent
                        radius: Look.dockCardRadius
                        color: Look.surfaceColor("high")
                    }

                    Loader {
                        id: loader
                        width: parent.width
                        sourceComponent: section.group === "calendar" ? calendar : section.group === "weather" ? weather : section.group === "home" ? home : media
                        onLoaded: Object.assign(item, section.modelData.props ?? {})
                    }

                    // A right click the section leaves alone opens "Show on" (120).
                    TapHandler {
                        enabled: section.group !== "home" && sectionPick.menuOn
                        acceptedButtons: Qt.RightButton
                        onTapped: sectionPick.toggle()
                    }
                    WidgetMonitorPick {
                        id: sectionPick
                        anchors.fill: parent
                        group: section.group
                        screenName: root.screenName
                        radius: Look.dockCardRadius
                    }

                    Component {
                        id: calendar
                        CalendarWidgetContent {
                            width: section.width
                            height: implicitHeight
                            layout: ["s", "m", "l"].includes(section.modelData.size) ? section.modelData.size : "m"
                            screenName: root.screenName
                            view: root.calendarView
                            maxWidth: section.width
                            wantHeight: section.filling ? root.fillHeight : (section.modelData.height ?? 0)
                            color: "transparent"
                            // The lists fade into what is under the section.
                            base: root.cards ? Look.surfaceColor("high") : Look.surfaceColor(Look.barLevel)
                            floating: false
                            shareChip: false
                            bordered: false
                            radius: 0
                        }
                    }
                    Component {
                        id: weather
                        WeatherWidgetContent {
                            width: section.width
                            color: "transparent"
                            floating: false
                            bordered: false
                            radius: 0
                        }
                    }
                    Component {
                        id: home
                        HomeWidgetContent {
                            width: section.width
                            popup: true
                            color: "transparent"
                            floating: false
                            bordered: false
                            radius: 0
                        }
                    }
                    Component {
                        id: media
                        MediaWidgetContent {
                            width: section.width
                            player: root.mediaPlayer
                            players: root.mediaPlayers
                            screenName: root.screenName
                            dpr: root.dpr
                            color: "transparent"
                            floating: false
                            bordered: false
                            radius: 0
                        }
                    }
                }
            }
        }
    }

    function report(group: string, h: var): void {
        if (heights[group] === h)
            return;
        const next = Object.assign({}, heights);
        if (h === undefined || h <= 0)
            delete next[group];
        else
            next[group] = h;
        heights = next;
    }
}
