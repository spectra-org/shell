pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../../contracts" as Contracts
import "../bar"

// On-screen display state. Data only, no visuals. Pops up on a change
// of the sink volume/mute, the mic volume/mute or a monitor's brightness and
// hides after `hide_delay_ms` unless the pointer is on it (`hovered`, reported by
// the design).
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
    // Monitor name -> 0-100, controllable monitors only. {} without a daemon.
    readonly property var brightness: Daemon.state?.brightness ?? ({})
    // The keyboard backlight {level, max}; max 0 without one.
    readonly property var kbd: Daemon.state?.kbd_backlight ?? ({
            level: 0,
            max: 0
        })
    // The monitor whose brightness changed last ("" none yet): the OSD shows
    // its value and, with more than one, its name (166 BO1).
    property string brightnessTarget: ""
    readonly property bool brightnessNamed: Object.keys(brightness).length > 1

    // A screen's name for the OSD: "Built-in" for a laptop panel, else
    // the monitor's model (its EDID), else its port.
    function screenLabel(name: string): string {
        if (/^(eDP|LVDS|DSI)/.test(name))
            return "Built-in";
        for (const m of Hyprland.monitors.values)
            if (m.name === name)
                return m.lastIpcObject?.model || name;
        return name;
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

    // Whether a fullscreen window has this monitor: on its special
    // workspace while one is open (bar Specials), else on its active one.
    function fullscreenOn(name) {
        const m = Hyprland.monitors.values.find(x => x.name === name);
        if (!m)
            return false;
        const special = Specials.byMonitor[name] ?? "";
        if (special !== "") {
            const ws = Hyprland.workspaces.values.find(w => w.name === "special:" + special);
            return ws?.hasFullscreen ?? false;
        }
        return m.activeWorkspace?.hasFullscreen ?? false;
    }

    // Whether another monitor touches this monitor's `edge` ("left" |
    // "right" | "top" | "bottom"): the pointer crosses that edge to change
    // monitors, so a hover strip there would fire on every crossing.
    function edgeShared(name, edge) {
        const all = Hyprland.monitors.values;
        const m = all.find(x => x.name === name);
        if (!m)
            return false;
        // Logical size: Hyprland reports pixels; scale and a 90/270 turn change it.
        const size = x => {
            const turned = (x.lastIpcObject?.transform ?? 0) % 2 === 1;
            const s = x.scale > 0 ? x.scale : 1;
            return {
                w: (turned ? x.height : x.width) / s,
                h: (turned ? x.width : x.height) / s
            };
        };
        const a = size(m);
        return all.some(o => {
            if (o === m)
                return false;
            const b = size(o);
            const overlapY = o.y < m.y + a.h && m.y < o.y + b.h;
            const overlapX = o.x < m.x + a.w && m.x < o.x + b.w;
            if (edge === "right")
                return overlapY && Math.abs(o.x - (m.x + a.w)) <= 1;
            if (edge === "left")
                return overlapY && Math.abs(o.x + b.w - m.x) <= 1;
            if (edge === "bottom")
                return overlapX && Math.abs(o.y - (m.y + a.h)) <= 1;
            return overlapX && Math.abs(o.y + b.h - m.y) <= 1;
        });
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
        return (any || list.includes(name)) && !fullscreenOn(name);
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

    function setBrightness(monitor, value) {
        if (!monitor)
            return;
        Daemon.send({
            type: "brightness",
            monitor: monitor,
            value: Math.max(0, Math.min(100, Math.round(value)))
        });
    }

    // `step` is +/-N steps of the daemon's `step_percent`.
    function stepBrightness(monitor, step) {
        if (!monitor)
            return;
        Daemon.send({
            type: "brightness",
            monitor: monitor,
            step: step
        });
    }

    // The keyboard backlight to a level.
    function setKbd(level) {
        Daemon.send({
            type: "kbd_brightness",
            value: Math.max(0, Math.min(100, Math.round(level)))
        });
    }

    // A brightness key: the daemon's `[brightness] keys` picks the screens.
    function brightnessKey(step) {
        Daemon.send({
            type: "brightness_key",
            focused: Hyprland.focusedMonitor?.name ?? null,
            step: step
        });
    }

    function stepKbd(step) {
        Daemon.send({
            type: "kbd_brightness",
            step: step
        });
    }

    // --- Change detection -------------------------------------------------
    //
    // No pop-up at start, on a daemon (re)connect or a default-node switch: a
    // change counts only 1 s after its value first became known, after
    // `Daemon.connected` turned true and after the node id changed. Checks are
    // deferred (Qt.callLater) and compare snapshots, so the order in which
    // the Audio bindings update during a switch doesn't matter.

    readonly property int quietMs: 1000
    // Until when every change is ignored (daemon connect, singleton start).
    property real quietUntil: 0
    // Last seen values: {id, v, m} or null while not ready; brightness map.
    property var lastSink: null
    property real sinkQuietUntil: 0
    property var lastSource: null
    property real sourceQuietUntil: 0
    property var lastBrightness: ({})
    // Monitor name -> time until which its brightness changes are ignored.
    property var brightnessQuietUntil: ({})
    property var lastKbd: null

    function quietNow(until) {
        return Date.now() < Math.max(until, quietUntil);
    }

    // Returns [snapshot, whether a counted change happened].
    function diffNode(ready, id, v, m, last, quietField) {
        if (!ready)
            return [null, false];
        const snap = {
            id: id,
            v: v,
            m: m
        };
        if (last === null || last.id !== id) {
            root[quietField] = Date.now() + quietMs;
            return [snap, false];
        }
        const changed = last.v !== v || last.m !== m;
        return [snap, changed && !quietNow(root[quietField])];
    }

    // audio@1: the default output and input, for the designs and the keys.
    readonly property Contracts.Audio audio: Contracts.Audio {}
    readonly property bool sinkReady: audio.state.output?.ready ?? false
    readonly property int sinkId: audio.state.defaultSink ?? -1
    readonly property real volume: sinkReady ? audio.state.output.volume : 0
    readonly property bool muted: sinkReady && audio.state.output.muted
    readonly property bool sourceReady: audio.state.input?.ready ?? false
    readonly property int sourceId: audio.state.defaultSource ?? -1
    readonly property real micVolume: sourceReady ? audio.state.input.volume : 0
    readonly property bool micMuted: sourceReady && audio.state.input.muted

    // Clamped to [0, 1] (the OSD's rings and sliders).
    function setVolume(input: bool, v: real): void {
        audio.setVolume(input, Math.max(0, Math.min(1, v)));
    }
    function changeVolume(input: bool, delta: real, max: real): void {
        audio.changeVolume(input, delta, max, false);
    }
    function toggleMute(input: bool): void {
        audio.setMuted(input, !(input ? micMuted : muted));
    }

    function check() {
        const sink = diffNode(sinkReady, sinkId, volume, muted, lastSink, "sinkQuietUntil");
        lastSink = sink[0];
        const source = diffNode(sourceReady, sourceId, micVolume, micMuted, lastSource, "sourceQuietUntil");
        lastSource = source[0];

        const now = Date.now();
        const cur = brightness;
        const quiet = Object.assign({}, brightnessQuietUntil);
        let bright = false;
        for (const name of Object.keys(cur)) {
            if (lastBrightness[name] === undefined) {
                quiet[name] = now + quietMs;
            } else if (lastBrightness[name] !== cur[name] && !quietNow(quiet[name] ?? 0)) {
                // Any screen's change shows (on the focused one, named), so
                // keys = "panel" or "all" still show what changed.
                bright = true;
                brightnessTarget = name;
            }
        }
        for (const name of Object.keys(quiet)) {
            if (cur[name] === undefined)
                delete quiet[name];
        }
        brightnessQuietUntil = quiet;
        lastBrightness = Object.assign({}, cur);
        const k = kbd.max > 0 ? kbd.level : null;
        const kbdChanged = lastKbd !== null && k !== null && k !== lastKbd && !quietNow(0);
        lastKbd = k;

        if (sink[1] && has("volume"))
            show("volume");
        else if (source[1] && has("mic"))
            show("mic");
        else if (bright && has("brightness"))
            show("brightness");
        else if (kbdChanged && has("keyboard"))
            show("keyboard");
    }

    function queueCheck() {
        Qt.callLater(root.check);
    }

    Connections {
        target: root.audio

        function onStateChanged() {
            root.queueCheck();
        }
    }

    onBrightnessChanged: queueCheck()
    onKbdChanged: queueCheck()

    Connections {
        target: Daemon

        function onConnectedChanged() {
            if (Daemon.connected)
                root.quietUntil = Date.now() + root.quietMs;
        }
    }

    Component.onCompleted: {
        quietUntil = Date.now() + quietMs;
        check();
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

    LightKeys {
        osd: root
    }

    // Volume keys: the default output by the focused monitor's
    // `[bar.audio] step` up to its `max`; the OSD shows even when the value
    // can't move (at 0 or max). No daemon needed (the built-in bar default).
    function stepVolume(dir) {
        const a = BarConfig.forScreen(Hyprland.focusedMonitor?.name ?? "").audio ?? {};
        const step = Number(a.step) > 0 ? Number(a.step) : 0.05;
        audio.changeVolume(false, dir * step, a.max ?? 1, true);
        if (has("volume"))
            show("volume");
    }

    GlobalShortcut {
        appid: "spectra"
        name: "volume_up"
        description: "Raise the output volume by [bar.audio] step"
        onPressed: root.stepVolume(1)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "volume_down"
        description: "Lower the output volume by [bar.audio] step"
        onPressed: root.stepVolume(-1)
    }

    GlobalShortcut {
        appid: "spectra"
        name: "volume_mute"
        description: "Mute or unmute the output"
        onPressed: {
            root.toggleMute(false);
            if (root.has("volume"))
                root.show("volume");
        }
    }

    GlobalShortcut {
        appid: "spectra"
        name: "mic_mute"
        description: "Mute or unmute the microphone"
        onPressed: {
            root.toggleMute(true);
            if (root.has("mic"))
                root.show("mic");
        }
    }
}
