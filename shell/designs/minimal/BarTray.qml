pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/bar"
import "blocks"
import "motion"

// Tray: every item's own icon (recolour: in the theme's colours), grouped
// per the tray config. `look` "pills": each group its own pill, a gap
// between; "divider": one pill, a thin line between groups. A
// collapsed group ends in a chevron that opens it in place and turns.
Column {
    id: root

    // "tray" or "tray:<name>".
    required property string entry
    required property var cfg
    // The bar's BarPopoutState (null: no popouts, e.g. the gallery).
    property var popouts: null
    // Tray items to show instead of the live ones (null = live), e.g. fakes
    // in the gallery.
    property var items: null

    // Groups opened by hand, by key. Kept here so a tray change doesn't reset them.
    property var expanded: ({})
    readonly property var groups: Tray.groupsFor(entry, cfg, items)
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
                    model: body.group.items

                    TrayIcon {}
                }
            }
        }

        Item {
            visible: body.group.collapsed
            width: Look.barWidth
            height: Look.barTrayToggleClosed

            Accessible.role: Accessible.Button
            Accessible.name: body.open ? "Collapse tray group" : "Show " + body.group.items.length + " more tray items"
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
        required property var modelData

        readonly property string key: "tray:" + (modelData.id ?? "")

        width: Look.barWidth
        height: Look.barIconSize + Look.barTrayGap

        Accessible.role: Accessible.Button
        Accessible.name: icon.modelData.title || icon.modelData.id
        Accessible.onPressAction: icon.modelData.onlyMenu ? icon.pin() : icon.modelData.activate()

        // Centre in the bar window's coordinates.
        function centre(): real {
            return icon.mapToItem(null, 0, icon.height / 2).y;
        }
        function pin(): void {
            root.popouts?.pin("tray", icon.key, icon.modelData, icon.centre());
        }

        // recolour: the theme's colours instead of the app's own.
        TrayIconImage {
            // Whole pixels (crisp), not anchors.centerIn.
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - height) / 2)
            size: Look.barIconSize
            source: icon.modelData.icon
            tinted: root.cfg?.recolour ?? true
            tint: root.cfg?.tint ?? "spread"
            strength: root.cfg?.tint_strength ?? 0.6
            spreadBy: root.cfg?.spread_by ?? "hue"
            trayItem: icon.modelData
            trayItems: root.items
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
            onContainsMouseChanged: {
                if (containsMouse)
                    root.popouts?.hover("tray", icon.key, icon.modelData, icon.centre());
                else
                    root.popouts?.unhover(icon.key);
            }
            onClicked: event => {
                if (event.button === Qt.LeftButton) {
                    if (icon.modelData.onlyMenu)
                        icon.pin();
                    else
                        icon.modelData.activate();
                } else if (event.button === Qt.MiddleButton) {
                    icon.modelData.secondaryActivate();
                } else {
                    icon.pin();
                }
            }
            onWheel: event => {
                if (event.angleDelta.y !== 0)
                    icon.modelData.scroll(event.angleDelta.y, false);
                else if (event.angleDelta.x !== 0)
                    icon.modelData.scroll(event.angleDelta.x, true);
            }
        }

        // Removed under the pointer (the item left the tray): let go.
        Component.onDestruction: {
            if (mouse.containsMouse)
                root.popouts?.unhover(icon.key);
        }
    }
}
