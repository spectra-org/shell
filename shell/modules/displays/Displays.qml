pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "draft.js" as Draft

// Display settings (182), data only: the daemon's `displays` part, the
// page's draft (edited here, applied as a whole), the Keep? countdown, the
// Super+P picker (spectra:displays) and Identify.
//   info: state.displays; outputs: by map number
//   draft: [setting] being edited; dirty, changes; selected (a connector)
//   set(conn, field, value), drop(conn, x, y) (the daemon snaps it), reset()
//   apply(), keep(), revert(), preset(kind, output), identify(), setMain(conn|null)
//   forget(), copy("lua"|"nix"|"line")
//   trying, secondsLeft; identifying (3 s after Identify)
//   picker: pickerOpen, pickerIndex, pickerOptions, pickerScreen; openPicker(), pick(i), closePicker()
//   newSet: a set of monitors without a saved layout appeared; notice: its
//   pill shows (10 s)
Singleton {
    id: root

    readonly property var info: Daemon.state?.displays ?? {
        enable: false,
        outputs: [],
        trying: null,
        profiles: [],
        new_set: false,
        loaded: null
    }
    readonly property bool enabled: info.enable === true
    readonly property var outputs: (info.outputs ?? []).slice().sort((a, b) => a.number - b.number)
    readonly property var trying: info.trying ?? null

    property var draft: []
    property string selected: ""
    readonly property int changes: Draft.changes(draft, outputs)
    readonly property bool dirty: changes > 0

    function output(conn: string): var {
        return outputs.find(o => o.now.output === conn) ?? null;
    }
    function setting(conn: string): var {
        return draft.find(s => s.output === conn) ?? null;
    }
    function reset(): void {
        draft = outputs.map(o => Object.assign({}, o.now));
        if (!outputs.some(o => o.now.output === selected))
            selected = outputs.find(o => o.main)?.now.output ?? outputs[0]?.now.output ?? "";
    }
    // A new reading resets the draft unless it holds unapplied edits.
    onOutputsChanged: if (!dirty || draft.length !== outputs.length)
        reset()

    function set(conn: string, field: string, value: var): void {
        draft = Draft.edit(draft, conn, field, value);
    }

    property int _snapSeq: 0
    function drop(conn: string, x: int, y: int): void {
        draft = Draft.edit(Draft.edit(draft, conn, "x", Math.round(x)), conn, "y", Math.round(y));
        _snapSeq += 1;
        Daemon.send({
            type: "displays_snap",
            seq: _snapSeq,
            outputs: draft,
            moved: conn
        });
    }
    readonly property var _snapped: info.snapped ?? null
    on_SnappedChanged: if (_snapped && _snapped.seq === _snapSeq)
        draft = _snapped.outputs

    function apply(): void {
        Daemon.send({
            type: "displays_apply",
            outputs: draft
        });
    }
    function keep(): void {
        Daemon.send({
            type: "displays_keep"
        });
    }
    function revert(): void {
        Daemon.send({
            type: "displays_revert"
        });
    }
    function preset(kind: string, conn: var): void {
        Daemon.send({
            type: "displays_preset",
            preset: kind,
            output: conn ?? null
        });
    }
    function identify(): void {
        Daemon.send({
            type: "displays_identify"
        });
    }
    function setMain(conn: var): void {
        Daemon.send({
            type: "displays_main",
            output: conn
        });
    }
    function forget(): void {
        if (info.profile)
            Daemon.send({
                type: "displays_forget",
                profile: info.profile
            });
    }
    function copy(what: string): void {
        Quickshell.clipboardText = what === "nix" ? info.export_nix ?? "" : what === "line" ? info.include_line ?? "" : info.export_lua ?? "";
    }

    // The countdown, from the daemon's seconds, restarted per try.
    property int secondsLeft: 0
    onTryingChanged: {
        secondsLeft = trying?.seconds ?? 0;
        if (trying)
            _tick.restart();
        else
            _tick.stop();
    }
    readonly property Timer _tick: Timer {
        interval: 1000
        repeat: true
        onTriggered: root.secondsLeft = Math.max(0, root.secondsLeft - 1)
    }

    // Identify: 3 s from a growing count while live (never the first state).
    readonly property int identifySeq: info.identify_seq ?? 0
    property int _seenIdentify: -1
    property bool identifying: false
    onIdentifySeqChanged: {
        if (Daemon.live && _seenIdentify >= 0 && identifySeq > _seenIdentify) {
            identifying = true;
            _identifyEnd.restart();
        }
        _seenIdentify = identifySeq;
    }
    readonly property Timer _identifyEnd: Timer {
        interval: 3000
        onTriggered: root.identifying = false
    }
    readonly property bool newSet: enabled && info.new_set === true
    // The shell-wide notice: 10 s when a new set appears while live.
    property bool notice: false
    onNewSetChanged: {
        notice = newSet && Daemon.live;
        if (notice)
            _noticeEnd.restart();
    }
    readonly property Timer _noticeEnd: Timer {
        interval: 10000
        onTriggered: root.notice = false
    }

    // The Super+P picker (QP1) on the focused monitor.
    property bool pickerOpen: false
    property int pickerIndex: 0
    property string pickerScreen: ""
    readonly property var pickerOptions: Draft.options(outputs)
    function openPicker(): void {
        if (!enabled || outputs.length < 2)
            return;
        if (pickerOpen) {
            pickerIndex = (pickerIndex + 1) % pickerOptions.length;
            return;
        }
        pickerScreen = Hyprland.focusedMonitor?.name ?? "";
        pickerIndex = 0;
        pickerOpen = true;
    }
    function pick(i: int): void {
        const o = pickerOptions[i];
        pickerOpen = false;
        if (o)
            preset(o.kind, o.output);
    }
    function closePicker(): void {
        pickerOpen = false;
    }

    GlobalShortcut {
        appid: "spectra"
        name: "displays"
        description: "Display picker: extend, mirror or one monitor (again: the next)"
        onPressed: root.openPicker()
    }
}
