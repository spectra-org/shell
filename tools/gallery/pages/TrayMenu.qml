import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../nodes/tray"

// The tray popout with a fake menu (no SystemTray, no D-Bus, no real
// menu is opened): the bar edge with fake tray items and the popout's shape
// and content beside it. Filled/flat: flush bar, joined with fillets;
// outlined: floating bar, the popout floats with the gap. Cases: hover on a
// Nextcloud-like menu (no header, the multi-line tooltip unused; a "User
// status" heading; app icons), pinned (id footer), its Apps submenu
// (title), no menu (the name), its account submenu inline, a right bar with checkboxes,
// radio buttons and a long label.
Page {
    id: page

    // Simple shapes as entry and item icons (gallery only).
    function svg(body) {
        return "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32">' + body + '</svg>');
    }
    function square(c) {
        return svg('<rect width="32" height="32" rx="9" fill="' + c + '"/>');
    }
    function glyph(kind) {
        const c = "#a5adcb";
        if (kind === "folder")
            return svg('<path d="M3 8h10l3 3h13v15H3z" fill="' + c + '"/>');
        if (kind === "globe")
            return svg('<circle cx="16" cy="16" r="12" fill="none" stroke="' + c + '" stroke-width="3"/><path d="M4 16h24M16 4v24" stroke="' + c + '" stroke-width="2"/>');
        if (kind === "sync")
            return svg('<circle cx="16" cy="16" r="10" fill="none" stroke="' + c + '" stroke-width="3" stroke-dasharray="20 6"/>');
        if (kind === "gear")
            return svg('<circle cx="16" cy="16" r="7" fill="none" stroke="' + c + '" stroke-width="5" stroke-dasharray="4 3"/><circle cx="16" cy="16" r="4" fill="' + c + '"/>');
        if (kind === "quit")
            return svg('<path d="M18 6H6v20h12M13 16h15M23 11l5 5-5 5" fill="none" stroke="' + c + '" stroke-width="3"/>');
        return svg('<circle cx="16" cy="16" r="9" fill="' + c + '"/>');
    }

    function entry(text, icon, extra) {
        return Object.assign({
            text: text,
            icon: !icon ? "" : icon.startsWith("data:") ? icon : glyph(icon),
            enabled: true,
            isSeparator: false,
            hasChildren: false,
            buttonType: 0,
            checkState: Qt.Unchecked,
            triggered: () => {}
        }, extra ?? {});
    }
    readonly property var sep: ({
            text: "",
            icon: "",
            enabled: true,
            isSeparator: true,
            hasChildren: false,
            triggered: () => {}
        })
    readonly property var settings: entry("Settings", "gear", {
        hasChildren: true,
        fakeChildren: [entry("General", "dot"), entry("Account", "dot"), entry("About", "dot")]
    })
    readonly property var menu: ({
            fakeChildren: [entry("Open folder", "folder"), entry("Open in browser", "globe"), entry("Sync now", "sync", {
                    enabled: false
                }), sep, settings, entry("Quit Nextcloud", "quit")]
        })
    readonly property var checksMenu: ({
            fakeChildren: [entry("Pause sync", "", {
                    buttonType: 1,
                    checkState: Qt.Checked
                }), entry("Show badge", "", {
                    buttonType: 1
                }), sep, entry("Wi-Fi only", "", {
                    buttonType: 2,
                    checkState: Qt.Checked
                }), entry("Any network", "", {
                    buttonType: 2
                }), sep, settings, entry("A very long entry label that has to be elided", "")]
        })
    // Nextcloud-like (as its live menu): an account line with its avatar
    // and a submenu, a disabled "User status" heading, entries with app
    // icons, an "Apps" submenu.
    function dot(c) {
        return svg('<circle cx="16" cy="16" r="10" fill="' + c + '"/>');
    }
    readonly property var account: entry("Alice (cloud.example-hosting.dev)", dot("#8aadf4"), {
        hasChildren: true,
        fakeChildren: [entry("Open in browser", "globe"), entry("Log out", "quit")]
    })
    readonly property var apps: entry("Apps", "", {
        hasChildren: true,
        fakeChildren: [entry("Files", "folder"), entry("Talk", "dot"), entry("Calendar", "dot")]
    })
    readonly property var nextcloud: ({
            fakeChildren: [account, entry("User status", "", {
                    enabled: false
                }), entry("Online", dot("#a6da95")), entry("Away", dot("#eed49f")), sep, entry("Open main dialog", ""), apps, entry("Settings…", ""), entry("Pause sync", ""), sep, entry("Quit Nextcloud", "")]
        })
    function trayItem(m) {
        return {
            id: "Nextcloud",
            title: "Nextcloud",
            menu: m
        };
    }

    function fake(id, c) {
        return {
            key: id,
            id: id,
            title: id,
            icon: square(c),
            status: "active",
            hasMenu: true,
            onlyMenu: false,
            categories: []
        };
    }
    Component.onCompleted: FakeTray.pin({
        items: [fake("discord", "#8aadf4"), fake("nextcloud", "#eed49f"), fake("kdeconnect", "#a6da95")],
        placed: []
    })
    Component.onDestruction: FakeTray.pin(null)

    // Named groups for the footer's "Move to group" (TM1).
    readonly property var trayCfg: ({
            move_menu: true,
            groups: [
                {
                    name: "chat",
                    items: ["discord"]
                },
                {
                    name: "sync",
                    items: ["nextcloud*"]
                }
            ]
        })

    readonly property var cases: [
        {
            label: "hover: no header (multi-line tooltip ignored), heading",
            submenu: "title",
            pinned: false,
            path: [],
            m: page.nextcloud,
            right: false
        },
        {
            label: "right-click (TM1): move to group open, id",
            submenu: "title",
            pinned: true,
            groups: true,
            path: ["Move to group"],
            m: page.menu,
            right: false
        },
        {
            label: "title: Apps submenu open",
            submenu: "title",
            pinned: false,
            path: ["Apps"],
            m: page.nextcloud,
            right: false
        },
        {
            label: "no menu: the name only",
            submenu: "inline",
            pinned: false,
            path: [],
            m: ({
                    fakeChildren: []
                }),
            right: false
        },
        {
            label: "inline: account submenu open",
            submenu: "inline",
            pinned: false,
            path: ["Alice (cloud.example-hosting.dev)"],
            m: page.nextcloud,
            right: false
        },
        {
            label: "right bar: checks, long label, move to group",
            submenu: "inline",
            pinned: true,
            groups: true,
            path: [],
            m: page.checksMenu,
            right: true
        }
    ]

    readonly property int boxWidth: Look.barWidth + 2 * Look.barMargin + Look.barPopoutMaxWidth + Look.space.lg
    readonly property int boxHeight: 500

    Grid {
        columns: 3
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

                // A screen corner: the desktop (a tone none of the bar levels
                // use, so the bar strip and the joint show), the bar along
                // the edge and its popout.
                Rectangle {
                    width: page.boxWidth
                    height: page.boxHeight
                    radius: Look.radiusSmall
                    // Floating (outlined): the desktop in the bar's own colour, as
                    // the mock's middle board, so the outlines carry it.
                    color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
                    clip: true

                    Surface {
                        id: bar
                        x: c.modelData.right ? parent.width - width - Look.barMargin : Look.barMargin
                        y: Look.barMargin
                        width: Look.barWidth
                        height: parent.height - 2 * Look.barMargin
                        level: Look.barLevel
                        radius: Look.barFloating ? Look.radiusFull : 0

                        TrayEntry {
                            id: tray
                            y: 140
                            cfg: ({
                                    groups: [],
                                    rest_collapsed: false,
                                    look: "pills",
                                    submenu: c.modelData.submenu
                                })
                        }
                    }

                    BarPopoutBody {
                        x: c.modelData.right ? 0 : Look.barWidth + 2 * Look.barMargin
                        width: parent.width - Look.barWidth - 2 * Look.barMargin
                        height: parent.height
                        shown: true
                        atRight: c.modelData.right
                        anchorY: tray.y + Look.barMargin + Look.space.xs + 1.5 * (Look.barIconSize + Look.barTrayGap)
                        content: Component {
                            TrayMenu {
                                item: page.trayItem(c.modelData.m)
                                pinned: c.modelData.pinned
                                menu: c.modelData.m
                                cfg: Object.assign({
                                    submenu: c.modelData.submenu
                                }, c.modelData.groups ? page.trayCfg : {})
                                initialPath: c.modelData.path
                            }
                        }
                    }

                    // The screen's outline, over the bar too (gallery only).
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: "transparent"
                        border.width: Look.stroke.hairline
                        border.color: Theme.outline
                    }
                }
            }
        }
    }
}
