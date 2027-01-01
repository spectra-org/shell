pragma ComponentBehavior: Bound

import QtQuick
import Spectra.Contracts as Contracts
import Spectra.Design
import Spectra.Design.Minimal
import "groups.js" as Groups

// The bar's tray entry: every item's own icon (recolour: in the theme's
// colours), grouped per the tray config. `look` "pills": each group its own
// pill, a gap between; "divider": one pill, a thin line between groups. A
// collapsed group ends in a chevron that opens it in place and turns.
//   cfg:     the bar's tray config ([bar.tray])
//   popouts: the bar's popout state (null: no popouts)
//   arg:     a named group (`tray:<arg>`), "" for the rest
//   fake:    a tray@1 scenario shown instead of the live state (gallery)
Column {
    id: root

    property var cfg: null
    property var popouts: null
    property string arg: ""
    property string fake: ""

    // Groups opened by hand, by key. Kept here so a tray change doesn't reset them.
    property var expanded: ({})

    Contracts.Tray {
        id: tray
        fake: root.fake
    }
    readonly property var items: tray.state.items ?? []
    readonly property var byKey: {
        const out = {};
        for (const i of items)
            out[i.key] = i;
        return out;
    }
    // Which icons go where, as text: the delegates are rebuilt only when this
    // changes, not when an icon or a title does (an app that animates its
    // icon would drop the hover under the pointer).
    readonly property string shape: JSON.stringify(Groups.groupsFor(arg, cfg, items, tray.state.placed).map(g => ({
                name: g.name,
                collapsed: g.collapsed,
                keys: g.items.map(i => i.key)
            })))
    readonly property var groups: JSON.parse(shape)
    readonly property bool divider: cfg?.look === "divider"
    // No shown items: the bar hides this entry, so it takes no spacing.
    readonly property bool empty: groups.length === 0

    width: Look.barWidth
    spacing: Look.space.sm

    function toggle(key) {
        const next = Object.assign({}, expanded);
        next[key] = !next[key];
        expanded = next;
    }

    Repeater {
        model: root.divider ? [] : root.groups

        Pill {
            id: pill
            required property var modelData
            required property int index

            anchors.horizontalCenter: root.horizontalCenter
            padding: Look.space.xs
            spacing: 0

            GroupBody {
                group: pill.modelData
                key: pill.modelData.name ?? ("#" + pill.index)
            }
        }
    }

    Pill {
        visible: root.divider
        anchors.horizontalCenter: root.horizontalCenter
        padding: Look.space.xs
        spacing: 0

        Repeater {
            model: root.divider ? root.groups : []

            Column {
                id: part
                required property var modelData
                required property int index

                Item {
                    visible: part.index > 0
                    width: Look.barWidth
                    height: Look.space.sm + Look.stroke.hairline

                    Rectangle {
                        anchors.centerIn: parent
                        width: Look.space.md
                        height: Look.stroke.hairline
                        radius: height / 2
                        color: Theme.outline
                    }
                }

                GroupBody {
                    group: part.modelData
                    key: part.modelData.name ?? ("#" + part.index)
                }
            }
        }
    }

    // One group's icons and, when collapsed, its chevron. Each row is
    // bar-wide (the click target) and one icon plus Look.barTrayGap high, so
    // icons sit barTrayGap apart (the popout menu's density) and the pill's
    // space.xs padding adds to half a gap at its ends.
    component GroupBody: Column {
        id: body

        required property var group
        required property string key
        readonly property bool open: !group.collapsed || root.expanded[key] === true

        Item {
            width: Look.barWidth
            height: body.open ? list.implicitHeight : 0
            clip: true

            Behavior on height {
                SpatialAnim {}
            }

            Column {
                id: list
                width: parent.width

                Repeater {
                    model: body.group.keys

                    TrayIcon {}
                }
            }
        }

        Item {
            visible: body.group.collapsed
            width: Look.barWidth
            height: Look.barTrayToggleClosed

            Accessible.role: Accessible.Button
            Accessible.name: body.open ? "Collapse tray group" : "Show " + body.group.keys.length + " more tray items"
            Accessible.onPressAction: root.toggle(body.key)

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggle(body.key)
            }

            Icon {
                anchors.centerIn: parent
                name: "expand_less"
                size: Look.barIconSize
                color: Theme.onSurfaceVariant
                rotation: body.open ? 0 : 180

                Behavior on rotation {
                    SpatialAnim {}
                }
            }
        }
    }

    // One item: left click activates (a menu-only item opens its popout
    // pinned), middle click the secondary action, right click opens the
    // popout pinned, scroll scrolls. Hover opens the popout.
    component TrayIcon: Item {
        id: icon
        required property string modelData

        readonly property var item: root.byKey[modelData] ?? null
        readonly property string key: "tray:" + modelData

        width: Look.barWidth
        height: Look.barIconSize + Look.barTrayGap

        Accessible.role: Accessible.Button
        Accessible.name: icon.item?.title || icon.item?.id || ""
        Accessible.onPressAction: icon.item?.onlyMenu ? icon.pin() : tray.activate(icon.modelData)

        // Centre in the bar window's coordinates.
        function centre(): real {
            return icon.mapToItem(null, 0, icon.height / 2).y;
        }
        // The popout: this node's menu view, for this item.
        function menu(): var {
            return {
                view: "tray-popout",
                arg: icon.modelData,
                cfg: root.cfg
            };
        }
        function pin(): void {
            root.popouts?.pin("view", icon.key, icon.menu(), icon.centre());
        }

        // recolour: the theme's colours instead of the app's own.
        TrayIconImage {
            // Whole pixels (crisp), not anchors.centerIn.
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            size: Look.barIconSize
            source: icon.item?.icon ?? ""
            tinted: root.cfg?.recolour ?? true
            tint: root.cfg?.tint ?? "spread"
            strength: root.cfg?.tint_strength ?? 0.6
            spreadBy: root.cfg?.spread_by ?? "hue"
            trayItem: icon.item
            trayItems: root.items
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onContainsMouseChanged: {
                if (containsMouse)
                    root.popouts?.hover("view", icon.key, icon.menu(), icon.centre());
                else
                    root.popouts?.unhover(icon.key);
            }
            onClicked: event => {
                if (event.button === Qt.LeftButton) {
                    if (icon.item?.onlyMenu)
                        icon.pin();
                    else
                        tray.activate(icon.modelData);
                } else if (event.button === Qt.MiddleButton) {
                    tray.secondary(icon.modelData);
                } else {
                    icon.pin();
                }
            }
            onWheel: event => {
                if (event.angleDelta.y !== 0)
                    tray.scroll(icon.modelData, event.angleDelta.y, false);
                else if (event.angleDelta.x !== 0)
                    tray.scroll(icon.modelData, event.angleDelta.x, true);
            }
        }

        // Removed under the pointer (the item left the tray): let go.
        Component.onDestruction: {
            if (mouse.containsMouse)
                root.popouts?.unhover(icon.key);
        }
    }
}
