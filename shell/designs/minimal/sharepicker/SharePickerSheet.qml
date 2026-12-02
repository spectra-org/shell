pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../../core"
import "../../../modules/sharepicker/picker.js" as P
import "../../../modules/sharepicker/columns.js" as C
import "../blocks"
import ".."

// SP1 (123, mockup SharePicker): the share picker's sheet. Sections Screens
// (a map of the real layout), Windows (type to filter) and Workspaces (a
// column per monitor each, 138), Region (handed to the area overlay), the
// restore switch, Cancel and a Share button that names its target, key
// hints. Visuals and keys only; the data comes in from Picker (or the gallery).
//   outputs, windows ([{handle, cls, title, address, ws, monitor, special,
//   shownOn, source}]),
//   workspaces ([{id, name, outputs, shownOn, monitor, count}]), section, restore,
//   captures, shot, main, remaining (seconds before it cancels; -1 = not yet)
//   answered(choice), cancelled(), regionAsked(), restoreToggled()
Item {
    id: root

    property var outputs: []
    property var windows: []
    property var workspaces: []
    property string section: "screens"
    property bool restore: false
    property bool captures: false
    property int shot: 0
    property string main: ""
    property int remaining: -1

    signal answered(var choice)
    signal cancelled
    signal regionAsked
    signal restoreToggled

    // The sheet's width (the mockup's 760) and the screen map's height.
    readonly property int sheetWidth: 760
    readonly property int mapHeight: 250

    property string query: ""
    readonly property var shownWindows: P.filter(windows, query)
    readonly property var order: P.screenOrder(outputs)
    property int screenAt: 0
    readonly property var winLayout: C.columns(outputs, shownWindows)
    readonly property var wsLayout: C.columns(outputs, workspaces)
    // -1 until a key or click picks one: until then each follows what the
    // focused monitor shows (Hyprland's data may come in late).
    property int windowAt: -1
    property int workspaceAt: -1
    readonly property int winIndex: windowAt >= 0 ? windowAt : C.start(winLayout, shownWindows, main)
    readonly property int wsIndex: workspaceAt >= 0 ? workspaceAt : C.start(wsLayout, workspaces, main)

    function count(w: var): string {
        return w.count === 0 ? "empty" : w.count === 1 ? "1 window" : w.count + " windows";
    }
    function wsCard(w: var): var {
        return {
            source: w.shownOn !== "" ? (Quickshell.screens.find(s => s.name === w.shownOn) ?? null) : null,
            mock: w.mock ?? [],
            glyph: "space_dashboard",
            title: C.isSpecial(w) ? w.name.slice(8) : w.name,
            subtitle: w.count === 0 ? "empty" : (w.shownOn !== "" ? "on screen · " : "hidden · ") + count(w)
        };
    }

    readonly property var current: {
        switch (section) {
        case "screens":
            return outputs[order[screenAt]] ?? null;
        case "windows":
            return shownWindows[winIndex] ?? null;
        case "workspaces":
            return workspaces[wsIndex] ?? null;
        }
        return null;
    }

    function share(): void {
        if (section === "region") {
            regionAsked();
            return;
        }
        const c = P.choice(section, current, restore);
        if (c)
            answered(c);
    }

    function go(s: string): void {
        if (s === "region") {
            regionAsked();
            return;
        }
        section = s;
    }

    function arrow(key: string): void {
        switch (section) {
        case "screens":
            if (key === "left" || key === "right")
                screenAt = P.move(screenAt, outputs.length, outputs.length, key);
            break;
        case "windows":
            windowAt = C.step(winLayout, winIndex, key);
            break;
        case "workspaces":
            workspaceAt = C.step(wsLayout, wsIndex, key);
            break;
        }
    }

    onQueryChanged: windowAt = -1
    Component.onCompleted: {
        const m = order.findIndex(i => outputs[i].name === main);
        screenAt = m >= 0 ? m : 0;
    }

    implicitWidth: sheetWidth
    implicitHeight: sheet.implicitHeight + Look.space.xl
    focus: true

    Keys.onPressed: event => {
        const k = event.key;
        if (k === Qt.Key_Escape) {
            if (query !== "")
                query = "";
            else
                cancelled();
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            share();
        } else if (k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Up || k === Qt.Key_Down) {
            arrow(k === Qt.Key_Left ? "left" : k === Qt.Key_Right ? "right" : k === Qt.Key_Up ? "up" : "down");
        } else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            const i = P.sections.indexOf(section);
            const n = (i + (k === Qt.Key_Tab ? 1 : P.sections.length - 2)) % (P.sections.length - 1);
            section = P.sections[n];
        } else if (k === Qt.Key_Space && !(section === "windows" && query !== "")) {
            restoreToggled();
        } else if (k === Qt.Key_Backspace && section === "windows") {
            query = query.slice(0, -1);
        } else if (k >= Qt.Key_1 && k <= Qt.Key_4 && query === "") {
            go(P.sections[k - Qt.Key_1]);
        } else if (section === "windows" && event.text.length === 1 && event.text >= " " && !(event.modifiers & Qt.ControlModifier)) {
            query += event.text;
        } else {
            return;
        }
        event.accepted = true;
    }

    Surface {
        anchors.fill: parent
        level: "normal"
        radius: Look.radiusLarge
        floating: true
    }

    Column {
        id: sheet
        x: Look.space.xl
        y: Look.space.xl
        width: parent.width - 2 * Look.space.xl
        spacing: Look.padding
        bottomPadding: Look.space.xl

        SheetHeader {
            width: parent.width
            remaining: root.remaining
        }

        Segmented {
            width: parent.width
            equal: true
            interactive: true
            options: [
                {
                    icon: "monitor",
                    text: "Screens"
                },
                {
                    icon: "select_window",
                    text: "Windows"
                },
                {
                    icon: "space_dashboard",
                    text: "Workspaces"
                },
                {
                    icon: "crop_free",
                    text: "Region"
                }
            ]
            current: P.sections.indexOf(root.section)
            onPicked: i => root.go(P.sections[i])
        }

        Field {
            visible: root.section === "windows"
            width: parent.width
            icon: "search"
            placeholder: "Type to filter by app or title"
            text: root.query
            ring: false
            enabled: false
        }

        ScreenMap {
            visible: root.section === "screens"
            width: parent.width
            height: root.mapHeight
            outputs: root.outputs
            current: root.order[root.screenAt] ?? -1
            captures: root.captures
            shot: root.shot
            main: root.main
            onPicked: i => root.screenAt = root.order.indexOf(i)
        }

        SourceColumns {
            visible: root.section === "windows"
            width: parent.width
            layout: root.winLayout
            items: root.shownWindows
            current: root.winIndex
            main: root.main
            captures: root.captures
            shot: root.shot
            card: w => ({
                        source: w.source,
                        glyph: "select_window",
                        appClass: w.cls,
                        title: w.title !== "" ? w.title : w.cls,
                        subtitle: w.cls + (w.ws !== "" ? " · workspace " + w.ws : "")
                    })
            empty: root.query !== "" ? {
                glyph: "search_off",
                title: "No window matches \"" + root.query + "\"",
                text: "Esc clears the filter."
            } : {
                glyph: "visibility_off",
                title: "No windows to offer",
                text: "xdph can't list windows here (no toplevel export). Share a screen, workspace or region."
            }
            emptyColumn: root.query !== "" ? "No match here" : "No windows here"
            onPicked: i => root.windowAt = i
            onActivated: i => {
                root.windowAt = i;
                root.share();
            }
        }

        SourceColumns {
            visible: root.section === "workspaces"
            width: parent.width
            layout: root.wsLayout
            items: root.workspaces
            card: w => root.wsCard(w)
            empty: ({
                    glyph: "space_dashboard",
                    title: "No workspaces to offer",
                    text: "xdph has no workspace capture here."
                })
            emptyColumn: "No workspaces here"
            current: root.wsIndex
            main: root.main
            captures: root.captures
            shot: root.shot
            onPicked: i => root.workspaceAt = i
            onActivated: i => {
                root.workspaceAt = i;
                root.share();
            }
        }

        SheetFooter {
            width: parent.width
            restore: root.restore
            target: root.section === "screens" ? (root.current?.name ?? "") : root.section === "windows" ? "this window" : root.section === "workspaces" ? "workspace " + (root.current?.name ?? "") : "this region"
            shareText: P.shareLabel(root.section, root.current)
            // Every label it can show, so its width never changes with the choice.
            shareTexts: root.outputs.map(o => P.shareLabel("screens", o)).concat(root.workspaces.map(w => P.shareLabel("workspaces", w)), ["Share this window", "Share"])
            canShare: root.current !== null
            onRestoreToggled: root.restoreToggled()
            onShared: root.share()
            onCancelled: root.cancelled()
        }
    }
}
