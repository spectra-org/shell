pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/osd"
import "../../modules/osd/levels.js" as Levels
import "blocks"
import "osd"

// The OSD: one level per slot entry, in a column or a row.
//   drawer:  the rings on one surface joined to the screen edge (the
//            surface and its motion are OsdPanel's EdgeDrawer; here
//            only the rings with the drawer's padding)
//   discs:   a ring per value on its own round disc, no shared background
//   card:    the rings on one rounded card (radiusLarge, not a pill)
//   bare:    rings and symbols only
//   sliders: thick sliders with their icon, on the card
// Ring: wheel changes the value, a click on volume or mic toggles mute.
// Slider: drag or wheel on the track, a click on the icon toggles mute.
// Muted: the off symbol, ring/slider in the quiet colour (outline).
// OsdPanel is the window around it.
//   rows:     slot entries to show, in order ("volume", "brightness" …)
//   levels:   level@1's state (default: live)
//   shown:    entry -> the level last shown for it (default: live)
//   monitor:  this screen's name
//   look:     "drawer" | "discs" | "card" | "bare" | "sliders" (default:
//             state.osd)
//   vertical: a column (true) or a row
//   active:   track the pointer (the window is shown)
//   numbers:  show every ring's number (gallery)
//   hoverNow: (read) the pointer is over the OSD
Item {
    id: panel

    property var rows: []
    property var levels: Osd.levels
    property var shown: Osd.lastShown
    property string monitor: ""
    property string look: {
        const l = Osd.info.look;
        return (l === "discs" || l === "card" || l === "bare" || l === "sliders") ? l : "drawer";
    }
    property bool vertical: true
    property bool active: false
    property bool numbers: false

    // Set by the HoverHandler in hoverLoader, reset when it is destroyed.
    property bool hoverNow: false

    function level(entry: string): var {
        return Levels.pick(levels, entry, shown[entry], monitor);
    }

    // The name beside a ring: a screen's level has one while the entry has
    // several screens (166 BO1), another level its own label.
    function nameOf(entry: string): string {
        const l = level(entry);
        if (!l || !l.monitor)
            return l?.label ?? "";
        return Levels.screens(levels, entry) > 1 ? l.label || Screens.label(l.monitor) : "";
    }

    readonly property bool _rings: look !== "sliders"
    readonly property bool _card: look === "card" || look === "sliders"
    // Card and drawer: padding and gaps of the card.
    readonly property bool _framed: _card || look === "drawer"
    readonly property int _pad: _framed ? Look.osdCardPad : 0
    readonly property int _gap: _framed ? Look.osdCardGap : Look.osdRingGap
    // A name beside the ring (BO1, KB): rings in a column only.
    readonly property bool _labelled: _rings && vertical && rows.some(e => nameOf(e) !== "")
    readonly property int _labelW: _labelled ? 3 * Look.control.sm : 0

    // The size is worked out from the tokens, not from the Grid: a hidden
    // window doesn't lay out, and the hover strip needs the size while the
    // OSD is hidden. One cell: a ring's box, or a slider (as wide as its
    // track or icon in a column; as high as its track or icon in a row).
    readonly property int _cellW: _rings ? (vertical ? Look.osdRing + (_labelled ? _labelW + Look.space.sm : 0) : Look.osdRingRow) : (vertical ? Math.max(Look.osdTrack, Look.icon.md) : Look.osdSliderRowLength)
    readonly property int _cellH: _rings ? (vertical ? Look.osdRing : Look.osdRingRow) : (vertical ? Look.osdSliderHeight : Math.max(Look.osdTrackRow, Look.icon.md))
    readonly property int _n: rows.length
    readonly property bool _stacked: vertical && _rings
    readonly property int _along: _n > 0 ? _n * (_stacked ? _cellH : _cellW) + (_n - 1) * _gap : 0

    implicitWidth: _n > 0 ? (_stacked ? _cellW : _along) + 2 * _pad : 0
    implicitHeight: _n > 0 ? (_stacked ? _along : _cellH) + 2 * _pad : 0
    width: implicitWidth
    height: implicitHeight

    Surface {
        anchors.fill: parent
        visible: panel._card
        radius: Look.osdCardRadius
        floating: true
    }

    // Recreated on every show: a handler kept across an unmap could still
    // think it's hovered (Wayland may send no leave then).
    Loader {
        anchors.fill: parent
        active: panel.active

        sourceComponent: Item {
            Component.onDestruction: panel.hoverNow = false

            HoverHandler {
                onHoveredChanged: panel.hoverNow = hovered
            }
        }
    }

    Grid {
        id: grid
        x: panel._pad
        y: panel._pad
        // Rings: a column or a row. Sliders always stand side by side
        // (vertical sliders at an edge, horizontal ones in a row).
        columns: panel._stacked ? 1 : Math.max(1, panel._n)
        spacing: panel._gap
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Repeater {
            model: panel.rows

            OsdEntry {
                required property string modelData

                level: panel.level(modelData)
                name: panel.nameOf(modelData)
                labelWidth: panel._labelW
                look: panel.look
                rings: panel._rings
                vertical: panel.vertical
                active: panel.active
                numbers: panel.numbers
            }
        }
    }
}
