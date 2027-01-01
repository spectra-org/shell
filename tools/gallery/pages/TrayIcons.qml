import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../nodes/tray"

// Tray icon theming with a fake menu (no SystemTray, no D-Bus, no real
// menu is opened): menu_icons "glyphs" | "tint" | "app", tint "accent" | "shade" |
// "primary" | "spread" | "none" (the strips), and the bar's tray icons with recolour on (all but "app")
// and off ("app"). The menu mixes entries named by icon name
// (image://icon/<name>?path=<dir>, as Quickshell gives a DBusMenu icon-name;
// served from tools/gallery/icons), pixmap-style icons matched by label
// only, unmatched realistic app icons (tinted / as sent) and checkbox rows
// without an icon.
Page {
    id: page

    // Theme icons the gallery serves itself (tools/gallery/icons; the
    // provider loads <path>/<name> when the theme has no such icon).
    readonly property string iconDir: Qt.resolvedUrl("../icons").toString().replace(/^file:\/\//, "")
    function named(n) {
        return "image://icon/" + n + "?path=" + iconDir;
    }
    readonly property string folderPix: FakeTray.svg('<path d="M3 8h10l3 3h13v15H3z" fill="#eed49f"/>')
    readonly property string syncPix: FakeTray.svg('<circle cx="16" cy="16" r="10" fill="none" stroke="#8aadf4" stroke-width="3" stroke-dasharray="20 6"/>')

    function entry(text, icon, extra) {
        return Object.assign({
            text: text,
            icon: icon,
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
    readonly property var menu: ({
            fakeChildren: [entry("Alice (cloud.example.dev)", FakeTray.cloudIcon), entry("Online", FakeTray.dot("#2ec27e")), entry("Do not disturb", FakeTray.dot("#e01b24")), sep,
                // icon names
                entry("Open document", page.named("document-open")), entry("Configure Widget", page.named("configure")),
                // pixmaps, matched by label
                entry("Open folder", page.folderPix), entry("Sync now", page.syncPix, {
                    enabled: false
                }), entry("Pause sync", page.syncPix),
                // pixmap, unmatched: the app icon (tinted unless "app")
                entry("Bitwarden", FakeTray.shieldIcon), entry("WhatsApp", FakeTray.greenIcon), entry("Teams", FakeTray.teamsIcon), entry("VPN", FakeTray.redBlueIcon), entry("Up to date", FakeTray.checkIcon), entry("Discord", FakeTray.chatIcon), entry("Frobnicate", FakeTray.multiIcon), entry("Display", FakeTray.lineIcon), entry("Apps", FakeTray.multiIcon, {
                    hasChildren: true,
                    fakeChildren: [entry("Files", page.folderPix), entry("Chat", FakeTray.chatIcon), entry("Vault", FakeTray.shieldIcon)]
                }), sep, entry("Show badge", "", {
                    buttonType: 1,
                    checkState: Qt.Checked
                }), sep, entry("Quit", page.named("application-exit-symbolic"))]
        })
    readonly property var cases: [
        {
            label: "glyphs, tint primary, recolour on",
            icons: "glyphs",
            tint: "primary",
            recolour: true
        },
        {
            label: "menu_icons tint, tint accent, recolour on",
            icons: "tint",
            tint: "accent",
            recolour: true
        },
        {
            label: "menu_icons app, recolour off",
            icons: "app",
            tint: "accent",
            recolour: false
        },
        {
            label: "menu_icons tint, tint shade, recolour on",
            icons: "tint",
            tint: "shade",
            recolour: true
        },
        {
            label: "menu_icons tint, tint none (as the apps ship them), recolour on",
            icons: "tint",
            tint: "none",
            recolour: true
        },
        {
            label: "menu_icons tint, tint primary, inline Apps submenu",
            icons: "tint",
            tint: "primary",
            recolour: true,
            submenu: "inline",
            path: ["Apps"]
        },
        {
            label: "tint spread (spread_by hue; default), your apps",
            icons: "tint",
            tint: "spread",
            recolour: true,
            yours: true
        },
        {
            label: "tint spread, spread_by app, your apps",
            icons: "tint",
            tint: "spread",
            spreadBy: "app",
            recolour: true,
            yours: true
        },
        {
            label: "tint accent, your apps",
            icons: "tint",
            tint: "accent",
            recolour: true,
            yours: true
        }
    ]

    readonly property int boxWidth: Look.barWidth + 2 * Look.barMargin + Look.barPopoutMaxWidth + Look.space.lg
    readonly property int boxHeight: 900

    Column {
        spacing: Look.space.xl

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

                    readonly property var states: ({
                            "tray@1": c.modelData.yours ? "yours" : "icons"
                        })

                    Rectangle {
                        Component.onCompleted: Cells.add(c.modelData.label, this)
                        width: page.boxWidth
                        height: page.boxHeight
                        radius: Look.radiusSmall
                        color: Look.barFloating ? Theme.surface : Theme.secondaryContainer
                        clip: true

                        Surface {
                            x: Look.barMargin
                            y: Look.barMargin
                            width: Look.barWidth
                            height: parent.height - 2 * Look.barMargin
                            level: Look.barLevel
                            radius: Look.barFloating ? Look.radiusFull : 0

                            Case {
                                states: c.states
                                TrayBar {
                                    y: 140
                                    cfg: ({
                                            groups: [],
                                            rest_collapsed: false,
                                            look: "pills",
                                            submenu: "title",
                                            menu_icons: c.modelData.icons,
                                            recolour: c.modelData.recolour,
                                            tint: c.modelData.tint,
                                            spread_by: c.modelData.spreadBy ?? "hue"
                                        })
                                }
                            }
                        }

                        Case {
                            states: c.states
                            BarPopoutBody {
                                x: Look.barWidth + 2 * Look.barMargin
                                width: parent.width - Look.barWidth - 2 * Look.barMargin
                                height: parent.height
                                shown: true
                                atRight: false
                                anchorY: 140 + Look.barMargin + Look.space.xs + 1.5 * (Look.barIconSize + Look.barTrayGap)
                                content: Component {
                                    TrayPopout {
                                        arg: "nextcloud"
                                        menu: page.menu
                                        cfg: ({
                                                spread_by: c.modelData.spreadBy ?? "hue",
                                                submenu: c.modelData.submenu ?? "title",
                                                menu_icons: c.modelData.icons,
                                                tint: c.modelData.tint
                                            })
                                        pinned: false
                                        initialPath: c.modelData.path ?? []
                                    }
                                }
                            }
                        }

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

        // Sharpness: Signal-like and WhatsApp-like icons at bar size and
        // twice that, as sent (plain Image at device pixels) and through
        // TrayIconImage (untinted, accent, shade, none, primary); edges must match.
        Column {
            spacing: Look.space.sm

            Label {
                role: "caption"
                text: "sharpness: as sent, untinted, accent, shade, none, primary (1x, 2x)"
            }
            Repeater {
                model: [Look.barIconSize, 2 * Look.barIconSize]

                Row {
                    id: strip
                    required property int modelData
                    spacing: Look.space.md

                    Repeater {
                        model: [FakeTray.signalIcon, FakeTray.greenIcon]

                        Row {
                            id: one
                            required property string modelData
                            spacing: Look.space.sm

                            Image {
                                width: strip.modelData
                                height: strip.modelData
                                source: one.modelData
                                sourceSize.width: strip.modelData * Screen.devicePixelRatio
                                sourceSize.height: strip.modelData * Screen.devicePixelRatio
                            }
                            Repeater {
                                model: [
                                    {
                                        tinted: false,
                                        tint: "accent"
                                    },
                                    {
                                        tinted: true,
                                        tint: "accent"
                                    },
                                    {
                                        tinted: true,
                                        tint: "shade"
                                    },
                                    {
                                        tinted: true,
                                        tint: "none"
                                    },
                                    {
                                        tinted: true,
                                        tint: "primary"
                                    }
                                ]

                                TrayIconImage {
                                    required property var modelData
                                    size: strip.modelData
                                    source: one.modelData
                                    tinted: modelData.tinted
                                    tint: modelData.tint
                                }
                            }
                        }
                    }
                }
            }
        }

        // tint_strength: the same icons (accent) at 1.0, 0.75, 0.6 and 0.5,
        // on the bar's surface next to the bar's own glyphs (barIconColor).
        Column {
            spacing: Look.space.sm

            Label {
                role: "caption"
                text: "accent (A) at tint_strength 1.0 / 0.75 / 0.6 / 0.5, primary (P) at 1.0 / 0.6, then the bar's own glyphs"
            }
            Repeater {
                model: [["accent", 1.0], ["accent", 0.75], ["accent", 0.6], ["accent", 0.5], ["primary", 1.0], ["primary", 0.6]]

                Surface {
                    id: lvl
                    required property var modelData
                    width: strengthRow.width + 2 * Look.space.md
                    height: Look.barIconSize + 2 * Look.space.sm
                    level: Look.barLevel
                    radius: Look.radiusFull

                    Row {
                        id: strengthRow
                        x: Look.space.md
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Look.space.md

                        Label {
                            role: "caption"
                            width: Look.icon.lg * 2
                            text: (lvl.modelData[0] === "primary" ? "P " : "A ") + lvl.modelData[1].toFixed(2)
                        }
                        Repeater {
                            model: [FakeTray.shieldIcon, FakeTray.greenIcon, FakeTray.teamsIcon, FakeTray.chatIcon, FakeTray.signalIcon, FakeTray.cloudIcon, FakeTray.redBlueIcon, FakeTray.checkIcon, FakeTray.multiIcon]

                            TrayIconImage {
                                required property string modelData
                                size: Look.barIconSize
                                source: modelData
                                tint: lvl.modelData[0]
                                strength: lvl.modelData[1]
                            }
                        }
                        Repeater {
                            model: ["schedule", "volume_up", "wifi", "bluetooth", "notifications"]

                            Icon {
                                required property string modelData
                                name: modelData
                                size: Look.barIconSize
                                color: Look.barIconColor
                            }
                        }
                    }
                }
            }
        }
    }
}
