pragma ComponentBehavior: Bound

import QtQuick
import Spectra.Design
import Spectra.Design.Minimal
import "menuSymbols.js" as MenuSymbols

// One entry of a tray menu level (TrayMenu): a separator, a section
// heading, or a row with its icon, label and trailing check or chevron; in
// inline mode its submenu unfolds underneath.
//   tray: the TrayMenu (its config, path, push/run and `subMenu`)
//   list: the TrayMenuList this entry is in
Column {
    id: entry

    required property var modelData
    required property var tray
    required property var list

    readonly property bool separator: modelData.isSeparator ?? false
    readonly property bool usable: modelData.enabled ?? true
    readonly property bool sub: modelData.hasChildren ?? false
    readonly property int checkType: modelData.buttonType ?? 0
    readonly property bool checked: (modelData.checkState ?? Qt.Unchecked) === Qt.Checked
    // A disabled entry that does nothing and has no icon (Nextcloud's
    // "User status"): a section heading. Disabled actions with an icon
    // stay dimmed rows.
    readonly property bool heading: !separator && !usable && !sub && checkType === 0 && !hasIcon
    // A checkbox / radio state or a submenu chevron at the end.
    readonly property bool trailing: sub || checkType !== 0
    readonly property bool hasIcon: (modelData.icon ?? "") !== ""
    // The theme glyph for this entry ("glyphs" only; "" = none found).
    readonly property string glyph: entry.tray.menuIcons === "glyphs" && hasIcon && !separator ? MenuSymbols.glyphFor(modelData.icon ?? "", text) : ""
    readonly property string text: entry.tray.oneLine(modelData.text ?? "")
    readonly property color fg: !usable ? Theme.outline : list.depth > 0 ? Theme.onSurfaceVariant : Theme.onSurface
    // Left edge of the label: after the icon column when the level has one.
    readonly property real labelX: Look.space.sm + (list.icons ? Look.menuIconSize + Look.menuGap : 0)
    readonly property real natural: separator ? 0 : Math.max(heading ? Look.space.sm + labelM.advanceWidth + Look.space.sm : labelX + labelM.advanceWidth + (entry.trailing ? Look.menuGap + Look.menuIconSize : 0) + Look.space.sm, subList.item ? Look.menuIndent + subList.item.natural : 0)
    TextMetrics {
        id: labelM
        font: entry.heading ? headingLabel.font : rowLabel.font
        text: entry.text
    }

    // Inline mode: this row's submenu is open (reset with the popout).
    property bool open: false
    onOpenChanged: {
        if (open)
            entry.tray.refreshSoon();
    }
    Connections {
        target: entry.tray
        function onGenerationChanged() {
            entry.open = entry._initiallyOpen();
        }
    }
    function _initiallyOpen(): bool {
        return entry.tray.inline && sub && entry.tray.initialPath.indexOf(modelData.text) >= 0;
    }
    // Rows open from the start (initialPath) show open without motion.
    property bool _ready: false
    Component.onCompleted: {
        open = _initiallyOpen();
        _ready = true;
    }

    width: list.width

    TrayMenuLine {
        visible: entry.separator
        width: entry.width
    }

    Item {
        visible: entry.heading
        width: entry.width
        height: Look.icon.lg

        Label {
            id: headingLabel
            x: Look.space.sm
            width: parent.width - x - Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            role: "label"
            color: Theme.onSurfaceVariant
            text: entry.text
            elide: Text.ElideRight
            maximumLineCount: 1
        }
    }

    ListRow {
        visible: !entry.separator && !entry.heading
        width: entry.width
        height: Look.control.sm
        radius: Look.menuRowRadius
        enabled: entry.usable
        lit: entry.open
        Accessible.name: entry.text

        onClicked: {
            if (entry.sub) {
                if (entry.tray.inline)
                    entry.open = !entry.open;
                else
                    entry.tray.push(entry.modelData);
            } else {
                entry.tray.run(entry.modelData);
            }
        }

        // menuIcons: a theme glyph in the text colour, else the
        // app's icon (tinted unless "app").
        Icon {
            visible: entry.list.icons && entry.hasIcon && entry.glyph !== ""
            x: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            size: Look.menuIconSize
            color: entry.fg
            name: entry.glyph
        }
        // The same path and colour as the bar's tray icons;
        // disabled entries dim by opacity.
        TrayIconImage {
            visible: entry.list.icons && entry.hasIcon && entry.glyph === ""
            x: Look.space.sm
            y: Math.round((parent.height - height) / 2)
            size: Look.menuIconSize
            source: entry.heading || entry.separator || entry.glyph !== "" ? "" : (entry.modelData.icon ?? "")
            tinted: entry.tray.menuIcons !== "app"
            tint: entry.tray.tint
            strength: entry.tray.tintStrength
            trayItem: entry.tray.item
            trayItems: entry.tray.items
            spreadBy: entry.tray.cfg?.spread_by ?? "hue"
            opacity: entry.usable ? 1 : Look.stateLayer.disabled
        }

        Label {
            id: rowLabel
            anchors.left: parent.left
            anchors.leftMargin: entry.labelX
            anchors.right: entry.trailing ? trail.left : parent.right
            anchors.rightMargin: entry.trailing ? Look.menuGap : Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            text: entry.text
            color: entry.fg
            elide: Text.ElideRight
            maximumLineCount: 1
        }

        Icon {
            id: trail
            visible: entry.trailing
            anchors.right: parent.right
            anchors.rightMargin: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            size: Look.menuIconSize
            color: entry.fg
            filled: entry.checked
            name: entry.sub ? "chevron_right" : entry.checkType === 2 ? (entry.checked ? "radio_button_checked" : "radio_button_unchecked") : (entry.checked ? "check_box" : "check_box_outline_blank")
            rotation: entry.sub && entry.open ? 90 : 0

            Behavior on rotation {
                enabled: entry._ready
                SpatialAnim {}
            }
        }
    }

    // Inline submenu: indented on a guide line; opened on demand.
    Item {
        id: fold
        visible: height > 0
        width: entry.width
        // The toggle animates; the entries arriving (a real menu loads
        // them after opening) do not.
        property real fraction: entry.open ? 1 : 0
        height: inner.height * fraction
        clip: true

        Behavior on fraction {
            enabled: entry._ready
            SpatialAnim {}
        }

        Item {
            id: inner
            width: parent.width
            height: (subList.item?.implicitHeight ?? 0) + 2 * Look.space.xs

            Rectangle {
                x: Look.space.md
                y: Look.space.xs
                width: Look.stroke.ring
                height: parent.height - 2 * Look.space.xs
                radius: width / 2
                color: Theme.outlineVariant
            }

            Loader {
                id: subList
                x: Look.menuIndent
                y: Look.space.xs
                width: parent.width - Look.menuIndent
                active: entry.tray.inline && entry.sub && (entry.open || fold.fraction > 0)
                sourceComponent: entry.tray.subMenu
                onLoaded: {
                    item.handle = Qt.binding(() => entry.modelData);
                    item.depth = entry.list.depth + 1;
                }
            }
        }
    }
}
