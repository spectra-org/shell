import QtQuick
import "../shell/designs/minimal"
import "../nodes/tray"

// A tray item's menu open beside the bar on the hero desk, close up (the
// docs site, 147): one per [bar.tray] menu_icons value, the same fake menu
// (TrayMenu's shapes in saturated app colours, away from the scheme's, so
// the tint shows), 16:9, grabbed 1280 px wide (SceneCase crop): the whole tray
// and the menu, no window cut at the edge. No SystemTray, no real menu.
Page {
    id: page

    // Simple shapes as an app's menu icons (gallery only).
    function svg(body) {
        return "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32">' + body + '</svg>');
    }
    readonly property var icons: ({
            folder: svg('<path d="M3 8h10l3 3h13v15H3z" fill="#ffb300"/>'),
            globe: svg('<circle cx="16" cy="16" r="12" fill="none" stroke="#0a84ff" stroke-width="3"/><path d="M4 16h24M16 4v24" stroke="#0a84ff" stroke-width="2"/>'),
            sync: svg('<circle cx="16" cy="16" r="10" fill="none" stroke="#2ecc40" stroke-width="3" stroke-dasharray="20 6"/>'),
            gear: svg('<circle cx="16" cy="16" r="7" fill="none" stroke="#9b30ff" stroke-width="5" stroke-dasharray="4 3"/><circle cx="16" cy="16" r="4" fill="#9b30ff"/>'),
            quit: svg('<path d="M18 6H6v20h12M13 16h15M23 11l5 5-5 5" fill="none" stroke="#ff3b30" stroke-width="3"/>')
        })
    function entry(text, icon) {
        return {
            text: text,
            icon: page.icons[icon],
            enabled: true,
            isSeparator: false,
            hasChildren: false,
            buttonType: 0,
            checkState: Qt.Unchecked,
            triggered: () => {}
        };
    }
    readonly property var item: ({
            id: "Nextcloud",
            title: "Nextcloud",
            menu: {
                fakeChildren: [entry("Open folder", "folder"), entry("Open in browser", "globe"), entry("Sync now", "sync"), entry("Settings", "gear"), entry("Quit Nextcloud", "quit")]
            }
        })

    Component.onCompleted: FakeTray.pin(FakeTray.state("yours"))
    Component.onDestruction: FakeTray.pin(null)

    Grid {
        columns: 3
        spacing: Look.space.xl

        Repeater {
            model: ["glyphs", "tint", "app"]

            SceneCase {
                id: c
                required property string modelData
                label: "menu " + modelData
                crop: ({
                        x: 0,
                        y: 560,
                        w: 640,
                        h: 360
                    })

                SceneDesk {
                    id: desk
                    bar: ({
                            entries: ["workspaces", "spacer", "tray", "weather", "clock", "audio", "modes"]
                        })

                    overlay: BarPopoutBody {
                        x: desk.barReserve
                        width: desk.width - desk.barReserve
                        height: desk.height
                        shown: true
                        anchorY: 700
                        content: Component {
                            TrayMenu {
                                item: page.item
                                menu: page.item.menu
                                cfg: ({
                                        submenu: "title",
                                        menu_icons: c.modelData
                                    })
                            }
                        }
                    }
                }
            }
        }
    }
}
