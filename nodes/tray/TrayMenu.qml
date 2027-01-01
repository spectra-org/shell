pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Services.SystemTray
import QtQuick
import Spectra.Contracts as Contracts
import Spectra.Design
import Spectra.Design.Minimal
import "groups.js" as Groups
import "itemKeys.js" as ItemKeys

// A tray item's menu in its bar popout (after Caelestia's
// modules/bar/popouts/TrayMenu.qml, GPL-3.0): no header, just the app's
// own entries (QsMenuOpener): icon, label (one line, elided), disabled
// dimmed, separators, checkboxes and radio buttons, a chevron on submenus. A disabled entry without a
// submenu, check or icon is a section heading (small, muted, no hover).
// Clicking an entry runs it and asks to close. Submenus (`submenu`):
//   "title":  the list slides over, under a row with a back arrow
//            and the submenu's name (click: back)
//   "inline": the row unfolds its entries underneath, indented on a
//            guide line, and its chevron turns down
// Pinned by right-click, TrayMenuFooter follows (move to group, tray id). A menu without
// entries shows the app's name (one muted line). The width fits the
// content (the popout's frame clamps it): naturalWidth is the widest line.
// The menu is the item's own DBusMenu, read here in the shell's qs from
// Quickshell's tray (found by tray@1's key): no entry passes the router.
//   cfg:         the bar's tray config (submenu, menu_icons, tint, the
//                footer's groups, spread_by)
//   popouts:     the bar's popout state (pinned, serial, close())
//   arg:         the item's key
//   item, items: tray@1's item and all of them
//   menu:        its menu handle; a fake one (gallery) is `{fakeChildren:
//                [...]}` with plain entry objects (text, icon, enabled,
//                isSeparator, hasChildren, fakeChildren, buttonType,
//                checkState, triggered()), so no real menu is ever opened
//   initialPath: entry texts to open at start or reset (gallery; "Move to
//                group" opens the footer's list)
//   fake:        a tray@1 scenario shown instead of the live state
Column {
    id: root

    property var cfg: null
    property var popouts: null
    property string arg: ""
    property string fake: ""
    property var items: tray.state.items ?? []
    property var item: items.find(i => i.key === arg) ?? null
    property var menu: ItemKeys.find(SystemTray.items.values, arg)?.menu ?? null
    property bool pinned: popouts?.pinned ?? false
    property var initialPath: []

    readonly property string submenu: cfg?.submenu ?? "title"
    readonly property string menuIcons: cfg?.menu_icons ?? "glyphs"
    readonly property string tint: cfg?.tint ?? "spread"
    readonly property real tintStrength: cfg?.tint_strength ?? 0.6
    readonly property int serial: popouts?.serial ?? 0

    Contracts.Tray {
        id: tray
        fake: root.fake
    }

    readonly property bool inline: submenu === "inline"
    readonly property bool fakeMenu: menu?.fakeChildren !== undefined
    // Title mode: the opened submenu entries, innermost last.
    property var stack: []
    readonly property var current: stack.length > 0 ? stack[stack.length - 1] : (menu ?? null)
    // Bumped on reset, so the inline rows close.
    property int generation: 0

    // The app's name: the SNI Title, else the id. Never the tooltip (apps
    // put multi-line status text there).
    readonly property string appName: oneLine(item?.title || item?.id || "")

    function oneLine(s: string): string {
        return s.replace(/\s*[\r\n]+\s*/g, " ").trim();
    }

    spacing: 0
    // The widest line (the popout fits itself to it).
    readonly property real naturalWidth: Math.max(_extraNatural, list.natural)

    function reset(): void {
        generation++;
        // Only when set: a new [] while `current` is being read is a loop.
        if (stack.length > 0)
            stack = [];
        footer.open = initialPath.indexOf("Move to group") >= 0;
        if (!inline)
            _openPath();
    }
    onSerialChanged: reset()
    // By key and menu: the item object is a new one on every state.
    onArgChanged: reset()
    onMenuChanged: reset()
    onSubmenuChanged: reset()
    Component.onCompleted: reset()

    // Title mode: follow initialPath from the root menu.
    function _openPath(): void {
        let handle = root.menu;
        const next = [];
        for (const text of initialPath) {
            const e = (handle?.fakeChildren ?? []).find(x => x.text === text && x.hasChildren);
            if (!e)
                break;
            next.push(e);
            handle = e;
        }
        if (next.length > 0)
            stack = next;
    }

    function push(entry: var): void {
        _slideFrom = 1;
        stack = stack.concat([entry]);
        refreshSoon();
    }
    function pop(): void {
        _slideFrom = -1;
        stack = stack.slice(0, -1);
    }
    function run(entry: var): void {
        entry.triggered();
        root.popouts?.close();
    }

    // Real menus: `keep` holds the root menu open the whole time, so moving
    // the list's opener to a submenu entry never drops the last reference
    // (Quickshell would then delete the whole DBusMenu, entry included,
    // and the submenu showed empty). Opening a submenu sends it "opened";
    // apps that fill submenus only then (Qt apps such as Nextcloud) may not
    // announce it, so the layout is fetched again a few times: an extra
    // reference on the menu handle makes Quickshell re-read the whole
    // layout (DBusMenuHandle::refHandle). Read-only; nothing is triggered.
    QsMenuOpener {
        id: keep
        menu: root.fakeMenu ? null : root.menu
    }
    QsMenuOpener {
        id: refresher
    }
    function refreshSoon(): void {
        if (keep.menu === null)
            return;
        refresh.left = 3;
        refresh.restart();
    }
    readonly property Timer refresh: Timer {
        property int left: 0
        interval: 250
        repeat: true
        onTriggered: {
            refresher.menu = keep.menu;
            refresher.menu = null;
            if (--left <= 0)
                stop();
        }
    }

    // In a title-mode submenu: the back arrow and the submenu's name, a
    // thin line under it.
    // Logical flags, not .visible (that follows the popout's own visibility,
    // which follows this width: a loop).
    readonly property bool inSub: stack.length > 0
    // A menu without entries shows the app's name instead (one muted line),
    // so the popout is never an empty box.
    readonly property bool noEntries: list.entries.length === 0
    // Natural text widths (not the labels' own: they are elided to the
    // width this sets, which would loop).
    TextMetrics {
        id: backM
        font: backName.font
        text: backName.text
    }
    TextMetrics {
        id: nameM
        font: emptyName.font
        text: emptyName.text
    }
    readonly property real _extraNatural: Math.max(inSub ? Look.space.xs + Look.icon.md + Look.space.xs + backM.advanceWidth + Look.space.sm : 0, pinned ? footer.natural : 0, noEntries ? 2 * Look.space.sm + nameM.advanceWidth : 0)

    Item {
        visible: root.inSub
        width: root.width
        height: Look.icon.lg

        Accessible.role: Accessible.Button
        Accessible.name: "Back"
        Accessible.onPressAction: root.pop()

        Icon {
            id: arrow
            x: Look.space.xs
            anchors.verticalCenter: parent.verticalCenter
            name: "arrow_back"
            size: Look.icon.md
            color: Theme.primary
        }
        Label {
            id: backName
            anchors.left: arrow.right
            anchors.leftMargin: Look.space.xs
            anchors.right: parent.right
            anchors.rightMargin: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            color: Theme.onSurfaceVariant
            text: root.inSub ? root.oneLine(root.stack[root.stack.length - 1].text ?? "") : ""
            elide: Text.ElideRight
            maximumLineCount: 1
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.pop()
        }
    }
    TrayMenuLine {
        visible: root.inSub
        width: root.width
    }

    Label {
        id: emptyName
        visible: root.noEntries
        x: Look.space.sm
        width: root.width - 2 * Look.space.sm
        height: Look.icon.lg
        verticalAlignment: Text.AlignVCenter
        role: "label"
        color: Theme.onSurfaceVariant
        text: root.appName
        elide: Text.ElideRight
        maximumLineCount: 1
    }

    // The current list; in title mode it slides in on push and pop.
    property int _slideFrom: 1
    onCurrentChanged: {
        slideX.from = _slideFrom * Look.space.xl;
        slide.restart();
    }
    Item {
        width: root.width
        height: list.implicitHeight
        clip: slide.running

        TrayMenuList {
            id: list
            tray: root
            width: parent.width
            handle: root.current
            depth: 0
        }

        ParallelAnimation {
            id: slide
            SmallAnim {
                id: slideX
                target: list
                property: "x"
                to: 0
            }
        }
    }

    // Pinned by right-click only; nothing on hover.
    TrayMenuFooter {
        id: footer
        visible: root.pinned && (root.item?.id ?? "") !== ""
        width: root.width
        item: root.item
        cfg: root.cfg
        tray: tray
        placements: tray.state.placed ?? []
        onMoved: root.popouts?.close()
    }

    // An inline submenu's level (TrayMenuEntry loads it).
    readonly property Component subMenu: Component {
        TrayMenuList {
            tray: root
        }
    }
}
