import QtQuick
import Quickshell.Services.SystemTray
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"

// The tray with fake items (no SystemTray, no D-Bus): two groups and a
// collapsed rest, both looks, closed and opened. A passive item must not show.
Page {
    id: page

    // A coloured square as the item's icon (gallery only).
    function square(c) {
        return "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="40" height="40"><rect width="40" height="40" rx="12" fill="' + c + '"/></svg>');
    }
    function fake(id, c, status) {
        return {
            id: id,
            title: id,
            tooltipTitle: "",
            icon: square(c),
            status: status ?? Status.Active,
            hasMenu: false,
            onlyMenu: false,
            activate: () => {},
            secondaryActivate: () => {},
            scroll: () => {},
            display: () => {}
        };
    }

    readonly property var items: [fake("discord", "#8aadf4"), fake("teams", "#7dc4e4"), fake("nextcloud", "#eed49f"), fake("kdeconnect", "#a6da95"), fake("idle-app", "#ed8796", Status.Passive), fake("vpn", "#c6a0f6"), fake("syncthing", "#8bd5ca"), fake("power", "#f5a97f")]
    readonly property var groupsCfg: [
        {
            name: null,
            items: ["discord", "teams"],
            collapsed: false
        },
        {
            name: null,
            items: ["nextcloud", "kdeconnect"],
            collapsed: false
        }
    ]
    readonly property var cases: [
        {
            label: "pills closed",
            look: "pills",
            open: false
        },
        {
            label: "pills opened",
            look: "pills",
            open: true
        },
        {
            label: "divider closed",
            look: "divider",
            open: false
        },
        {
            label: "divider opened",
            look: "divider",
            open: true
        }
    ]

    Row {
        spacing: Look.space.xl

        Repeater {
            model: page.cases

            Column {
                id: c
                required property var modelData
                spacing: Look.space.sm

                Label {
                    role: "caption"
                    text: c.modelData.label
                }

                Surface {
                    width: Look.barWidth
                    height: 400
                    level: Look.barLevel
                    radius: Look.barFloating ? Look.radiusFull : Look.radiusSmall

                    BarTray {
                        y: Look.barPadding
                        entry: "tray"
                        cfg: ({
                                groups: page.groupsCfg,
                                rest_collapsed: true,
                                look: c.modelData.look,
                                submenu: "title"
                            })
                        items: page.items
                        expanded: c.modelData.open ? {
                            "#2": true
                        } : {}
                    }
                }
            }
        }
    }
}
