pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/bluetooth"
import "../blocks"

// Bluetooth's devices (166 BT1), for the popout and Settings › Bluetooth:
// "Paired" (connected first; a row opens to Forget / Connect) and "Pair
// new" (found devices, unnamed ones last; Pair goes through the daemon's
// agent, its code shown large in a PairCard). Shown while Bluetooth is on.
//   bt:       the Bluetooth state (Bt.view or the gallery's)
//   opened:   a paired device's path opened
//   hideNames: every name reads "Hidden while sharing" (Settings, 178)
//   pairStarted(): Pair was clicked (the popout pins itself)
ColumnLayout {
    id: root

    property var bt: Bt.view
    property string opened: ""
    property bool hideNames: false
    signal pairStarted

    readonly property var pairing: bt.pairing
    // The device being paired, when it is not among the found ones.
    readonly property bool pairingAlone: pairing !== null && !bt.found.some(d => d.path === pairing.path)

    spacing: Look.space.xs

    function act(d: var, what: string): void {
        if (what === "connect")
            Bt.connect(d.path);
        else if (what === "disconnect")
            Bt.disconnect(d.path);
        else if (what === "forget") {
            Bt.forget(d.path);
            root.opened = "";
        } else if (what === "pair") {
            Bt.pair(d.path);
            root.pairStarted();
        }
    }

    SectionLabel {
        visible: root.bt.paired.length > 0
        Layout.fillWidth: true
        text: "Paired"
    }
    Repeater {
        model: root.bt.paired

        DeviceItem {
            required property var modelData
            Layout.fillWidth: true
            device: modelData
            hideNames: root.hideNames
            open: root.opened === modelData.path
            onPicked: root.opened = root.opened === modelData.path ? "" : modelData.path
            onAct: what => root.act(modelData, what)
        }
    }

    SectionLabel {
        Layout.fillWidth: true
        text: "Pair new"
        busyText: "Searching…"
        glyph: "bluetooth_searching"
        busy: root.bt.discovering
        spin: false
        onClicked: Bt.discover(true)
    }
    PairCard {
        visible: root.pairingAlone
        Layout.fillWidth: true
        pairing: root.pairing ?? ({})
        hideNames: root.hideNames
        onAnswer: accept => Bt.answer(accept)
    }
    Repeater {
        model: root.bt.found

        Loader {
            id: slot
            required property var modelData
            Layout.fillWidth: true
            sourceComponent: root.pairing !== null && root.pairing.path === modelData.path ? pairCard : row

            Component {
                id: row
                DeviceItem {
                    device: slot.modelData
                    paired: false
                    hideNames: root.hideNames
                    onAct: what => root.act(slot.modelData, what)
                }
            }
            Component {
                id: pairCard
                PairCard {
                    pairing: root.pairing
                    hideNames: root.hideNames
                    onAnswer: accept => Bt.answer(accept)
                }
            }
        }
    }
    Label {
        visible: root.bt.found.length === 0 && !root.pairingAlone
        Layout.fillWidth: true
        Layout.leftMargin: Look.space.xs
        Layout.bottomMargin: Look.space.xs
        role: "caption"
        color: Theme.onSurfaceVariant
        text: root.bt.discovering ? "Looking for devices in pairing mode" : "Nothing new nearby"
    }
}
