pragma ComponentBehavior: Bound

import Quickshell
import QtQuick
import "../../core"
import "../../modules/bar"
import "blocks"
import "motion"
import "traymenu"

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
// Pinned by right-click, BarTrayFooter follows (move to group, tray id). A menu without
// entries shows the app's name (one muted line). The width fits the
// content (BarPopoutBody clamps it): naturalWidth is the widest line.
//   item:        the tray item (`menu`, `id`, `title`); a fake one (gallery) has
//                `menu: {fakeChildren: [...]}` with plain entry objects (text, icon,
//                enabled, isSeparator, hasChildren, fakeChildren, buttonType,
//                checkState, triggered()), so no real menu is ever opened
//   pinned:      show the footer (BarTrayFooter)
//   trayCfg:     the bar's tray config (the footer's groups, spread_by)
//   submenu:     "title" | "inline"
//   menuIcons:   "glyphs" | "tint" | "app": entry icons as a theme
//                glyph (MenuSymbols; no match: the tinted app icon), the
//                app's icon in the theme's colours, or as sent
//   tint:        "accent" | "primary" | "spread" | "shade" | "none" (TrayIconImage)
//   tintStrength: 0-1: how much of the accent tinted icons get
//   serial:      a change resets the open submenus (a new open)
//   initialPath: entry texts to open at start or reset (gallery; "Move to
//                group" opens the footer's list)
//   closeRequested(): an entry ran
Column {
    id: root

    property var item: null
    property bool pinned: false
    property var trayCfg: null
    property string submenu: "title"
    property string menuIcons: "glyphs"
    property string tint: "spread"
    property real tintStrength: 0.6
    property int serial: 0
    property var initialPath: []

    signal closeRequested

    readonly property bool inline: submenu === "inline"
    readonly property bool fakeMenu: item?.menu?.fakeChildren !== undefined
    // Title mode: the opened submenu entries, innermost last.
    property var stack: []
    readonly property var current: stack.length > 0 ? stack[stack.length - 1] : (item?.menu ?? null)
    // Bumped on reset, so the inline rows close.
    property int generation: 0

    // The app's name: the SNI Title, else the id. Never the tooltip (apps
    // put multi-line status text there).
    readonly property string appName: oneLine(item?.title || item?.id || "")

    function oneLine(s: string): string {
        return s.replace(/\s*[\r\n]+\s*/g, " ").trim();
    }

    spacing: 0
    // The widest line (BarPopoutBody fits the popout to it).
    readonly property real naturalWidth: Math.max(_extraNatural, list.natural)

    function reset(): void {
        generation++;
        stack = [];
        footer.open = initialPath.indexOf("Move to group") >= 0;
        if (!inline)
            _openPath();
    }
    onSerialChanged: reset()
    onItemChanged: reset()
    onSubmenuChanged: reset()
    Component.onCompleted: reset()

    // Title mode: follow initialPath from the root menu.
    function _openPath(): void {
        let handle = item?.menu ?? null;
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
        root.closeRequested();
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
        menu: root.fakeMenu ? null : (root.item?.menu ?? null)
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
    BarTrayFooter {
        id: footer
        visible: root.pinned && (root.item?.id ?? "") !== ""
        width: root.width
        item: root.item
        trayCfg: root.trayCfg
        onMoved: root.closeRequested()
    }

    // An inline submenu's level (TrayMenuEntry loads it).
    readonly property Component subMenu: Component {
        TrayMenuList {
            tray: root
        }
    }
}
