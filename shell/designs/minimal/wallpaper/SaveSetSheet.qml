pragma ComponentBehavior: Bound

import QtQuick
import ".."
import "../../../core"
import "../../../modules/wallpaper"
import "../blocks"

// "Save current as set" (WSAVE2): a sheet over the picker with what every
// monitor shows now (drawn as the desk, role and connector on each), the
// name and where the colours come from (As config, Left, Main, Right, All).
// Enter saves, Esc cancels. Set `width`; the height follows.
//   shown:   the sheet is open: on true the name is focused
//   current: {screen: path} shown now (default: each screen's wallpaper)
Surface {
    id: sheet

    property bool shown: WallpaperSets.saving
    property var screens: WallpaperSets.screens
    property var current: {
        const m = {};
        for (const s of screens)
            m[s.name] = Wallpaper.forScreen(s.name).path ?? null;
        return m;
    }
    property int seedIndex: 0
    // The labels' column: as wide as the longer label.
    readonly property real labelWidth: colLabel.implicitWidth + Look.space.md
    property alias name: field.text

    level: "high"
    floating: true
    radius: Look.radiusLarge
    height: column.implicitHeight + 2 * Look.padding

    onShownChanged: {
        if (shown) {
            seedIndex = 0;
            field.text = "";
            field.forceActiveFocus();
        }
    }

    // The set the typed name already names, if any.
    readonly property var taken: WallpaperSets.all.find(s => s.name === field.text.trim()) ?? null
    readonly property bool blocked: field.text.trim() === "" || taken?.config === true

    function submit(): void {
        if (!blocked)
            WallpaperSets.save(field.text, WallpaperSets.seeds[seedIndex]);
    }

    MouseArea {
        anchors.fill: parent
    }

    Column {
        id: column
        x: Look.padding
        y: Look.padding
        width: parent.width - 2 * Look.padding
        spacing: Look.spacing

        Label {
            role: "title"
            color: Theme.onSurface
            text: "Save current as set"
        }

        SetCard {
            width: parent.width
            screens: sheet.screens
            tileHeight: Math.round(width * 0.16)
            set: ({
                    name: "",
                    placed: sheet.current,
                    seed: WallpaperSets.seeds[sheet.seedIndex]
                })
            roles: true
        }

        Row {
            spacing: Look.spacing
            Label {
                width: sheet.labelWidth
                anchors.verticalCenter: parent.verticalCenter
                role: "bodySmall"
                color: Theme.outline
                text: "Name"
            }
            Field {
                id: field
                width: column.width - sheet.labelWidth - Look.spacing
                placeholder: "Name this set"
                fill: Theme.surfaceContainerHighest
                error: sheet.taken?.config === true
                hint: sheet.taken === null ? "" : sheet.taken.config ? "declared in the config" : "replaces " + sheet.taken.name
                onAccepted: sheet.submit()
                onKeyPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        WallpaperSets.saving = false;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Tab) {
                        sheet.seedIndex = (sheet.seedIndex + 1) % WallpaperSets.seeds.length;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Backtab) {
                        sheet.seedIndex = (sheet.seedIndex + WallpaperSets.seeds.length - 1) % WallpaperSets.seeds.length;
                        event.accepted = true;
                    }
                }
            }
        }

        Row {
            spacing: Look.spacing
            Label {
                id: colLabel
                width: sheet.labelWidth
                anchors.verticalCenter: parent.verticalCenter
                role: "bodySmall"
                color: Theme.outline
                text: "Colours from"
            }
            Segmented {
                interactive: true
                track: Theme.surfaceContainerHighest
                options: WallpaperSets.seeds.map(s => ({
                            icon: "",
                            text: WallpaperSets.seedLabel(s, sheet.screens.length)
                        }))
                current: sheet.seedIndex
                onPicked: i => sheet.seedIndex = i
            }
        }

        Item {
            width: parent.width
            height: Look.control.md
            Row {
                anchors.right: parent.right
                spacing: Look.space.sm
                Button {
                    kind: "tonal"
                    text: "Cancel"
                    onClicked: WallpaperSets.saving = false
                }
                Button {
                    text: "Save"
                    enabled: !sheet.blocked
                    onClicked: sheet.submit()
                }
            }
        }
    }
}
