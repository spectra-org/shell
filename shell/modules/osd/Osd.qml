pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../../contracts" as Contracts
import "levels.js" as Levels

// On-screen display state. Data only, no visuals. Pops up when a level@1
// provider says `show` for a level in the slot (`entries`) and hides after
// `hide_delay_ms` unless the pointer is on it (`hovered`, reported by the
// design).
Singleton {
    id: root

    // Equal to OsdInfo::default(), used without a daemon.
    readonly property var defaultInfo: ({
            enable: true,
            entries: ["volume", "brightness", "keyboard"],
            hide_delay_ms: 2000,
            monitor: "focused",
            monitors: [],
            hidden: false,
            look: "drawer",
            orientation: "auto",
            hover: true
        })
    readonly property var info: Daemon.state?.osd ?? defaultInfo
    // level@1, {<node>: {levels}}.
    readonly property Contracts.Level level: Contracts.Level {
        onShow: id => root.showLevel(id)
    }
    readonly property var levels: level.state
    // Slot entry -> the level id last shown for it (which screen's).
    property var lastShown: ({})

    function showLevel(id: string): void {
        const entry = (info.entries ?? []).find(e => Levels.fits(e, id));
        if (entry === undefined)
            return;
        lastShown = Object.assign({}, lastShown, {
            [entry]: id
        });
        show(entry);
    }

    // The commands, on a level as Levels.pick gives it.
    function set(l: var, value: real): void {
        level.set(l.node, l.id, value);
    }
    function step(l: var, dir: int): void {
        level.step(l.node, l.id, dir);
    }
    function toggle(l: var): void {
        level.toggle(l.node, l.id);
    }

    property bool shown: false
    // Monitor name -> true while the pointer is on that screen's visible
    // panel. Each panel reports its own (setHovered), so one panel unmapping
    // without a leave event can't keep the OSD up for good.
    property var hoveredPanels: ({})
    // Monitor name -> true while the pointer is on that screen's edge strip.
    // Kept apart from hoveredPanels: hiding clears the panels only,
    // and the strip may still be under the pointer then.
    property var hoveredStrips: ({})
    readonly property bool hovered: Object.keys(hoveredPanels).length > 0 || Object.keys(hoveredStrips).length > 0

    function setHovered(name, on) {
        const next = _mark(hoveredPanels, name, on);
        if (next !== hoveredPanels)
            hoveredPanels = next;
    }

    // The screen a hover showed the OSD on ("" when a change showed it:
    // then it is on its targets, the focused monitor by default).
    property string hoverScreen: ""

    // Edge hover: the pointer on a strip shows the OSD at once on that
    // strip's screen, whichever is focused; it hides hide_delay_ms after the
    // pointer leaves both strip and OSD.
    function setStripHovered(name, on) {
        const next = _mark(hoveredStrips, name, on);
        if (next !== hoveredStrips)
            hoveredStrips = next;
        if (on && info.enable && !info.hidden) {
            hoverScreen = name;
            show("hover");
        }
    }

    function _mark(map, name, on) {
        if (!name || (map[name] === true) === on)
            return map;
        const next = Object.assign({}, map);
        if (on)
            next[name] = true;
        else
            delete next[name];
        return next;
    }

    // Whether this monitor gets the edge strip: hover on, the OSD
    // enabled and not hidden, the monitor one of its strip monitors and no
    // fullscreen window on it. Strip monitors: every monitor for "focused"
    // and "all" (hover follows the pointer, not focus), else the matched
    // list (every monitor when the spec matches none, as the focused
    // fallback could be any of them).
    function hoverOn(name) {
        if (!(info.hover ?? true) || !info.enable || info.hidden || !name)
            return false;
        const list = info.monitors ?? [];
        const any = info.monitor === "focused" || info.monitor === "all" || list.length === 0;
        return (any || list.includes(name)) && !Screens.fullscreenOn(name);
    }

    // Drop entries of screens that are gone (a panel can vanish without a
    // leave event).
    Connections {
        target: Quickshell

        function onScreensChanged() {
            const names = Quickshell.screens.map(s => s.name);
            root.hoveredPanels = root._prune(root.hoveredPanels, names);
            root.hoveredStrips = root._prune(root.hoveredStrips, names);
        }
    }

    // `map` without the screens not in `names` (the same object if none).
    function _prune(map, names) {
        const gone = Object.keys(map).filter(n => !names.includes(n));
        if (gone.length === 0)
            return map;
        const next = Object.assign({}, map);
        for (const n of gone)
            delete next[n];
        return next;
    }

    function has(entry) {
        return (info.entries ?? []).includes(entry);
    }

    // Whether the OSD belongs on this monitor (ignoring enable/hidden).
    function targets(name) {
        if (info.monitor === "all")
            return true;
        const list = info.monitors ?? [];
        if (info.monitor === "focused" || list.length === 0)
            return name === (Hyprland.focusedMonitor?.name ?? null);
        return list.includes(name);
    }

    // Where the OSD shows: the hovered screen after a hover, else its
    // targets.
    function visibleOn(name) {
        if (!info.enable || info.hidden)
            return false;
        return hoverScreen !== "" ? name === hoverScreen : targets(name);
    }

    // A change shows the OSD on its targets; while a hover has it up, a
    // change (e.g. the wheel on its ring) keeps it on the hovered screen.
    function show(reason) {
        if (!info.enable || info.hidden)
            return;
        if (reason !== "hover" && !shown)
            hoverScreen = "";
        shown = true;
        hideTimer.restart();
    }

    // --- Hiding ------------------------------------------------------------

    Timer {
        id: hideTimer
        interval: root.info.hide_delay_ms ?? 2000
        // Still under the pointer: look again after another delay.
        onTriggered: {
            if (root.hovered)
                hideTimer.restart();
            else
                root.shown = false;
        }
    }

    onHoveredChanged: {
        if (!hovered && shown)
            hideTimer.restart();
    }

    // A mode that hides the OSD (or `enable = false`) closes an open one.
    readonly property bool allowed: info.enable && !info.hidden
    onAllowedChanged: {
        if (!allowed) {
            hideTimer.stop();
            shown = false;
        }
    }

    onShownChanged: {
        if (!shown) {
            hoveredPanels = {};
            hoverScreen = "";
        }
    }
}
