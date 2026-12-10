pragma ComponentBehavior: Bound

import QtQuick
import "../../core"
import "../../modules/osd"
import "../../modules/audio"
import "blocks"
import "osd"

// The OSD: one value per entry, in a column or a row.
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
//   rows:        entries to show, in order ("volume", "mic", "brightness",
//                "keyboard")
//   monitor:     this screen's name (brightness)
//   look:        "drawer" | "discs" | "card" | "bare" | "sliders" (default:
//                state.osd)
//   vertical:    a column (true) or a row
//   active:      track the pointer (the window is shown)
//   numbers:     show every ring's number (gallery)
//   hoverNow:    (read) the pointer is over the OSD
//   volume, muted, micVolume, micMuted, brightness: values shown (default:
//                live; brightness 0-100 for `target`)
//   target:      the screen whose brightness shows (default: the one that
//                changed last, else `monitor`)
//   named:       name the screen beside the brightness ring (166 BO1;
//                default: more than one screen has a brightness)
//   kbd:         the keyboard backlight {level, max} (166 KB: its levels as
//                ring segments up to 10, labelled)
Item {
    id: panel

    property var rows: []
    property string monitor: ""
    property string look: {
        const l = Osd.info.look;
        return (l === "discs" || l === "card" || l === "bare" || l === "sliders") ? l : "drawer";
    }
    property bool vertical: true
    property bool active: false
    property bool numbers: false
    property real volume: Audio.volume
    property bool muted: Audio.muted
    property real micVolume: Audio.micVolume
    property bool micMuted: Audio.micMuted
    property string target: Osd.brightness[Osd.brightnessTarget] !== undefined ? Osd.brightnessTarget : monitor
    property int brightness: Osd.brightness[target] ?? 0
    property bool named: Osd.brightnessNamed
    property string screenLabel: Osd.screenLabel(target)
    property var kbd: Osd.kbd

    // Set by the HoverHandler in hoverLoader, reset when it is destroyed.
    property bool hoverNow: false

    readonly property bool _rings: look !== "sliders"
    readonly property bool _card: look === "card" || look === "sliders"
    // Card and drawer: padding and gaps of the card.
    readonly property bool _framed: _card || look === "drawer"
    readonly property int _pad: _framed ? Look.osdCardPad : 0
    readonly property int _gap: _framed ? Look.osdCardGap : Look.osdRingGap
    // A name beside the ring (BO1, KB): rings in a column only.
    readonly property bool _labelled: _rings && vertical && (rows.indexOf("keyboard") >= 0 || (named && rows.indexOf("brightness") >= 0))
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

            Item {
                id: entry

                required property string modelData
                readonly property bool isVolume: modelData === "volume"
                readonly property bool isMic: modelData === "mic"
                readonly property bool isKbd: modelData === "keyboard"
                readonly property bool canMute: isVolume || isMic
                readonly property bool off: isVolume ? panel.muted : isMic ? panel.micMuted : isKbd ? (panel.kbd.level ?? 0) === 0 : false
                readonly property string symbol: isVolume ? (off ? "volume_off" : "volume_up") : isMic ? (off ? "mic_off" : "mic") : isKbd ? "keyboard" : "light_mode"
                readonly property color accent: off ? Theme.outline : isVolume ? Theme.primary : isMic || isKbd ? Theme.tertiary : Theme.secondary

                // Brightness: the last wheel target not yet reported back;
                // -1 when none. Fast wheel ticks step from it instead of the
                // stale `current`.
                readonly property int current: panel.brightness
                property int pending: -1
                onCurrentChanged: {
                    if (current === pending)
                        pending = -1;
                }

                readonly property real value: isVolume ? panel.volume : isMic ? panel.micVolume : isKbd ? (panel.kbd.max > 0 ? panel.kbd.level / panel.kbd.max : 0) : (pending >= 0 ? pending : current) / 100
                // The label beside the ring: {name, value} or null.
                readonly property var label: isKbd ? {
                    name: "Keyboard",
                    value: off ? "Off" : panel.kbd.max > 10 ? Math.round(value * 100) + " %" : panel.kbd.level + " of " + panel.kbd.max
                } : (!isVolume && !isMic && panel.named) ? {
                    name: panel.screenLabel,
                    value: Math.round(value * 100) + " %"
                } : null

                // Rings: while the value changes, the symbol in the middle
                // fades to the percentage, and back after `numberMs`.
                property bool showNumber: false
                onValueChanged: {
                    if (panel.active) {
                        showNumber = true;
                        numberTimer.restart();
                    }
                }
                Timer {
                    id: numberTimer
                    interval: Look.osdNumberMs
                    onTriggered: entry.showNumber = false
                }

                function set(v: real): void {
                    if (isVolume) {
                        Audio.setVolume(v);
                    } else if (isMic) {
                        Audio.setMicVolume(v);
                    } else if (isKbd) {
                        Osd.setKbd(Math.round(v * panel.kbd.max));
                    } else {
                        pending = -1;
                        Osd.setBrightness(panel.target, v * 100);
                    }
                }
                function step(dir: int): void {
                    if (isVolume) {
                        Audio.changeVolume(dir * 0.05, Math.max(1, Audio.volume));
                    } else if (isMic) {
                        Audio.setMicVolume(Audio.micVolume + dir * 0.05);
                    } else if (isKbd) {
                        Osd.stepKbd(dir);
                    } else {
                        const base = pending >= 0 ? pending : current;
                        pending = Math.max(0, Math.min(100, base + dir * 5));
                        pendingReset.restart();
                        Osd.setBrightness(panel.target, pending);
                    }
                }
                function toggle(): void {
                    if (isVolume)
                        Audio.toggleMute();
                    else if (isMic)
                        Audio.toggleMicMute();
                }

                implicitWidth: view.item?.width ?? 0
                implicitHeight: view.item?.height ?? 0
                width: implicitWidth
                height: implicitHeight

                // The monitor may round or ignore a write: give up on the
                // pending value after a while and follow `current` again.
                Timer {
                    id: pendingReset
                    interval: 1500
                    onTriggered: entry.pending = -1
                }

                Loader {
                    id: view
                    sourceComponent: panel._rings ? ringView : sliderView
                }

                // A ring, its symbol in the middle; on a disc for `discs`.
                // Labelled (BO1, KB): the name and value to its left. The
                // keyboard's ring is split into its levels (up to 10).
                Component {
                    id: ringView

                    Item {
                        id: cell
                        readonly property int box: panel.vertical ? Look.osdRing : Look.osdRingRow
                        readonly property int inset: panel.vertical ? Look.osdRingInset : Look.osdRingInsetRow
                        readonly property int side: panel._labelled ? panel._labelW + Look.space.sm : 0
                        readonly property bool segments: entry.isKbd && panel.kbd.max > 0 && panel.kbd.max <= 10
                        implicitWidth: box + side
                        implicitHeight: box

                        Column {
                            visible: entry.label !== null
                            anchors.right: disc.left
                            anchors.rightMargin: Look.space.sm
                            anchors.verticalCenter: parent.verticalCenter
                            width: panel._labelW

                            Label {
                                width: parent.width
                                horizontalAlignment: Text.AlignRight
                                role: "bodyStrong"
                                elide: Text.ElideRight
                                text: entry.label?.name ?? ""
                            }
                            Label {
                                width: parent.width
                                horizontalAlignment: Text.AlignRight
                                role: "bodySmall"
                                tabular: true
                                color: Theme.onSurfaceVariant
                                text: entry.label?.value ?? ""
                            }
                        }

                        Item {
                            id: disc
                            anchors.right: parent.right
                            width: cell.box
                            height: cell.box

                            Surface {
                                anchors.fill: parent
                                visible: panel.look === "discs"
                                radius: Look.radiusFull
                                floating: true
                            }

                            Ring {
                                anchors.centerIn: parent
                                visible: !cell.segments
                                size: cell.box - 2 * cell.inset
                                thickness: Look.osdRingThickness
                                value: entry.value
                                accent: entry.accent
                            }
                            SegmentRing {
                                anchors.centerIn: parent
                                visible: cell.segments
                                size: cell.box - 2 * cell.inset
                                thickness: Look.osdRingThickness
                                steps: panel.kbd.max
                                lit: panel.kbd.level
                                accent: entry.accent
                            }

                            Icon {
                                anchors.centerIn: parent
                                name: entry.symbol
                                size: panel.vertical ? Look.osdRingIcon : Look.osdRingIconRow
                                filled: !entry.isKbd || !entry.off
                                color: entry.accent
                                // A step is not a percent: the keyboard keeps its symbol.
                                opacity: (entry.showNumber || panel.numbers) && !entry.isKbd ? 0 : 1

                                Behavior on opacity {
                                    EffectsAnim {}
                                }
                            }

                            Label {
                                anchors.centerIn: parent
                                role: panel.vertical ? Look.osdNumberRole : Look.osdNumberRoleRow
                                tabular: true
                                color: entry.accent
                                text: String(Math.round(entry.value * 100))
                                opacity: (entry.showNumber || panel.numbers) && !entry.isKbd ? 1 : 0

                                Behavior on opacity {
                                    EffectsAnim {}
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: entry.canMute ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: entry.toggle()
                                onWheel: w => {
                                    const dir = Math.sign(w.angleDelta.y);
                                    if (dir !== 0)
                                        entry.step(dir);
                                }
                            }
                        }
                    }
                }

                // A thick slider: icon under it (column) or before it (row).
                Component {
                    id: sliderView

                    Slider {
                        orientation: panel.vertical ? Qt.Vertical : Qt.Horizontal
                        interactive: true
                        thickness: panel.vertical ? Look.osdTrack : Look.osdTrackRow
                        width: panel.vertical ? implicitWidth : Look.osdSliderRowLength
                        height: panel.vertical ? Look.osdSliderHeight : implicitHeight
                        icon: entry.symbol
                        accent: entry.accent
                        value: entry.value
                        onMoved: v => entry.set(v)
                        onStepped: dir => entry.step(dir)
                        iconInteractive: entry.canMute
                        onIconClicked: entry.toggle()
                    }
                }
            }
        }
    }
}
