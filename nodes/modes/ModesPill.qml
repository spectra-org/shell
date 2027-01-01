pragma ComponentBehavior: Bound

import QtQuick
import Spectra
import Spectra.Contracts
import Spectra.Design
import Spectra.Design.Minimal

// The bar's modes pill: one symbol per mode that is on, nothing (no layout
// space) when none is, from modes@1. Sharing: with the share look "chip" the chip instead of
// the plain glyph; with "tab" or "bar" the glyph in error red.
//   cfg:     the layout's [bar.modes] (unused)
//   popouts: the bar's popout state (the chip's card)
//   host:    what the bar says about itself (null: nothing):
//            shareLook   the share indicator's look on this bar ("" none)
//            shareAt     the entry showing the chip ("sharing", "privacy":
//                        no second sign here)
Item {
    id: root

    required property var cfg
    property var popouts: null
    property var host: null

    readonly property string shareLook: host?.shareLook ?? ""
    readonly property var symbols: ({
            gaming: "sports_esports",
            sharing: "screen_share"
        })
    readonly property var shown: {
        // Without a provider the daemon's modes: a share never goes unseen.
        const names = daemon.absent && daemon.pinned === null ? Spectra.modes : (daemon.state.modes ?? []).filter(m => m.on).map(m => m.name);
        return (host?.shareAt === "sharing" || host?.shareAt === "privacy") ? names.filter(n => n !== "sharing") : names;
    }
    readonly property bool empty: shown.length === 0

    implicitHeight: column.implicitHeight

    Modes {
        id: daemon
    }

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Look.space.sm

        Repeater {
            model: root.shown

            Loader {
                id: slot
                required property string modelData
                readonly property bool chip: modelData === "sharing" && root.shareLook === "chip"

                anchors.horizontalCenter: parent?.horizontalCenter
                sourceComponent: chip ? chipComp : glyphComp

                Component {
                    id: chipComp
                    SharingChip {
                        popouts: root.popouts
                    }
                }
                Component {
                    id: glyphComp
                    Icon {
                        name: root.symbols[slot.modelData] ?? "radio_button_checked"
                        size: Look.barIconSize
                        color: slot.modelData === "sharing" && root.shareLook !== "" ? Theme.error : Look.barIconColor
                        Accessible.name: slot.modelData + " mode"
                    }
                }
            }
        }
    }
}
