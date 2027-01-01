// The windows that draw nothing at idle map only while shown (148): each
// one (bar popout, notification history drawer, OSD drawer, stats panel,
// widget dock, the retracting dock opened by spectra:dock with open =
// "reserve" and "overlay") is opened and closed three times on a real
// Wayland output.
// Checks: unmapped while closed (and its render thread gone), mapped at
// the open with the slide starting from its first frame (drawn frames
// between closed and open), the slide out drawn to its end before the
// unmap. Prints the trigger -> first frame time (Runner.qml runs them,
// FakeState.qml is what they read).
import Quickshell
import Quickshell.Wayland
import QtQuick
import "shell/core"
import "shell/designs/minimal"
import "shell/designs/minimal/notifications"
import "shell/modules/osd"
import "shell/modules/media"
import "shell/modules/dock"

ShellRoot {
    id: root

    readonly property var screen0: Quickshell.screens[0]
    readonly property string screenName: screen0?.name ?? ""
    // A stand-in for the bar the popout sits beside.
    PanelWindow {
        id: fakeBar
        screen: root.screen0
        anchors {
            left: true
            top: true
            bottom: true
        }
        implicitWidth: 40
        exclusiveZone: 0
        color: "transparent"
    }
    QtObject {
        id: popoutCtl
        property bool shown: false
        property bool pinned: false
        property real anchorY: 300
        function setPopoutHovered(on) {
        }
        function close() {
            shown = false;
        }
    }
    Component {
        id: popoutContent
        Rectangle {
            implicitWidth: 240
            implicitHeight: 160
            color: Theme.surface
        }
    }

    BarPopout {
        id: popout
        screen: root.screen0
        controller: popoutCtl
        barWindow: fakeBar
        atRight: false
        content: popoutContent
        Item {
            id: popoutHook
        }
    }
    HistoryPanel {
        id: history
        screen: root.screen0
        Item {
            id: historyHook
        }
    }
    OsdPanel {
        id: osd
        screen: root.screen0
        screenName: root.screenName
        Item {
            id: osdHook
        }
    }
    StatsPanel {
        id: stats
        screen: root.screen0
        Item {
            id: statsHook
        }
    }
    WidgetDock {
        id: dock
        screen: root.screen0
        edge: "right"
        Item {
            id: dockHook
        }
    }

    // name, window, frame hook, open(on)
    readonly property var pieces: [
        {
            name: "bar popout",
            win: popout,
            hook: popoutHook,
            set: on => popoutCtl.shown = on
        },
        {
            name: "history drawer",
            win: history,
            hook: historyHook,
            set: on => history.wanted = on
        },
        {
            name: "osd drawer",
            win: osd,
            hook: osdHook,
            set: on => Osd.shown = on
        },
        {
            name: "stats panel",
            win: stats,
            hook: statsHook,
            set: on => stats.wanted = on
        },
        {
            name: "widget dock",
            win: dock,
            hook: dockHook,
            windows: 2,
            set: on => Daemon.state = fakes.stateWith(!on)
        },
        {
            name: "retracting dock",
            win: dock,
            hook: dockHook,
            windows: 2,
            prep: () => Daemon.state = fakes.stateWith(false, {
                    retract: "main"
                }),
            set: on => Dock.setOpen(root.screenName, on),
            zone: true
        },
        {
            name: "overlay dock",
            win: dock,
            hook: dockHook,
            windows: 2,
            prep: () => Daemon.state = fakes.stateWith(false, {
                    retract: "main",
                    open: "overlay"
                }),
            set: on => Dock.setOpen(root.screenName, on),
            zone: false
        }
    ]

    Connections {
        target: popoutHook.Window.window
        function onFrameSwapped() {
            runner.onFrame("bar popout");
        }
    }
    Connections {
        target: historyHook.Window.window
        function onFrameSwapped() {
            runner.onFrame("history drawer");
        }
    }
    Connections {
        target: osdHook.Window.window
        function onFrameSwapped() {
            runner.onFrame("osd drawer");
        }
    }
    Connections {
        target: statsHook.Window.window
        function onFrameSwapped() {
            runner.onFrame("stats panel");
        }
    }
    Connections {
        target: dockHook.Window.window
        function onFrameSwapped() {
            runner.onFrame(runner.cur?.win === dock ? runner.cur.name : "widget dock");
        }
    }

    FakeState {
        id: fakes
        screenName: root.screenName
    }
    Runner {
        id: runner
        pieces: root.pieces
    }

    Component.onCompleted: {
        Router.pinned = fakes.pinned;
        Daemon.state = fakes.stateWith(true);
    }
}
