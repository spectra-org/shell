import QtQuick
import Quickshell.Widgets
import "../shell/core"
import "../shell/designs/minimal"
import "../nodes/tray"

// Tray icon tint crispness: on a transparent background (the PNG
// keeps alpha), per icon one row: an untinted IconImage, then
// TrayIconImage untinted, accent, shade, none, each in a 32 px cell at
// whole-pixel positions, at bar size. Diff the alpha channels per cell:
// the tint must not change a single alpha value. No page backdrop.
Item {
    id: page

    function svg(body) {
        return "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32">' + body + '</svg>');
    }
    readonly property var icons: [svg('<circle cx="16" cy="16" r="15" fill="#3a76f0"/><path d="M16 8.5a7.5 7.5 0 0 0-6.6 11l-1 3.6 3.7-1A7.5 7.5 0 1 0 16 8.5z" fill="none" stroke="#ffffff" stroke-width="1.8"/>'), svg('<circle cx="16" cy="16" r="15" fill="#25d366"/><path d="M16 7a9 9 0 0 0-7.8 13.5L7 25l4.6-1.2A9 9 0 1 0 16 7z" fill="#ffffff"/>'), svg('<path d="M16 2l12 4v9c0 7-5 12-12 15C9 27 4 22 4 15V6z" fill="#175ddc"/><path d="M16 6l8 2.7V15c0 4.8-3.3 8.5-8 10.6z" fill="#ffffff"/>'),
        // A 16 px pixmap (Nextcloud menu icons): shown at its own size, not stretched to 20.
        Qt.resolvedUrl("../icons/pixmap16.png")]
    readonly property int cell: 32

    implicitWidth: 5 * cell
    implicitHeight: icons.length * cell

    Repeater {
        model: page.icons

        Item {
            id: row
            required property string modelData
            required property int index
            y: index * page.cell
            width: 5 * page.cell
            height: page.cell

            IconImage {
                x: Math.round((page.cell - Look.barIconSize) / 2)
                y: x
                implicitSize: Look.barIconSize
                source: row.modelData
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
                    }
                ]

                TrayIconImage {
                    required property var modelData
                    required property int index
                    x: (index + 1) * page.cell + Math.round((page.cell - Look.barIconSize) / 2)
                    y: Math.round((page.cell - Look.barIconSize) / 2)
                    size: Look.barIconSize
                    source: row.modelData
                    tinted: modelData.tinted
                    tint: modelData.tint
                }
            }
        }
    }
}
