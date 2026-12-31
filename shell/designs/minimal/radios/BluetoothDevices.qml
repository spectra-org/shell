pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../contracts" as Contracts
import "../blocks"

// Bluetooth's devices (166 BT1), for the popout and Settings › Bluetooth:
// "Paired" (connected first; a row opens to Forget / Connect) and "Pair
// new" (found devices, unnamed ones last; Pair goes through pairing@1, the
// daemon's agent, its question in a PairCard). Shown while Bluetooth is on.
//   bt:       bluetooth@1's state (default: live)
//   current:  pairing@1's `pairing` (default: live)
//   opened:   a paired device's path opened
//   typed:    text in the pairing's PIN field (gallery)
//   hideNames: every name reads "Hidden while sharing" (Settings, 178)
//   pairStarted(): Pair was clicked or the pairing asks for a PIN (the
//                popout pins itself)
ColumnLayout {
    id: root

    property var bt: bluetooth.state
    property var current: pairs.state.pairing ?? null
    property string opened: ""
    property string typed: ""
    property bool hideNames: false
    signal pairStarted

    Contracts.Bluetooth {
        id: bluetooth
    }
    Contracts.Pairing {
        id: pairs
    }

    // The pairing with its device's name and icon from bluetooth@1.
    readonly property var pairing: {
        const p = root.current;
        if (!p)
            return null;
        const d = root.bt.found.concat(root.bt.paired).find(x => x.path === p.device);
        return Object.assign({
            path: p.device,
            name: d?.name ?? "",
            icon: d?.icon ?? ""
        }, p);
    }
    // The device being paired, when it is not among the found ones.
    readonly property bool pairingAlone: pairing !== null && !bt.found.some(d => d.path === pairing.path)

    spacing: Look.space.xs

    function act(d: var, what: string): void {
        if (what === "connect")
            bluetooth.connect(d.path);
        else if (what === "disconnect")
            bluetooth.disconnect(d.path);
        else if (what === "forget") {
            bluetooth.forget(d.path);
            root.opened = "";
        } else if (what === "pair") {
            pairs.pair(d.path);
            root.pairStarted();
        }
    }

    SectionLabel {
        visible: root.bt.paired.length > 0
        Layout.fillWidth: true
        text: "Paired"
    }
    Repeater {
        // Keyed rows (NetModel): a patch keeps an opened row and a pair card
        // with its typed PIN and the keyboard.
        model: NetModel {
            networks: root.bt.paired
            key: "path"
        }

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
        onClicked: bluetooth.discover(true)
    }
    Loader {
        active: root.pairingAlone
        visible: active
        Layout.fillWidth: true
        sourceComponent: pairCard
    }
    Repeater {
        model: NetModel {
            networks: root.bt.found
            key: "path"
            held: root.pairing !== null
        }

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
        }
    }
    Component {
        id: pairCard
        PairCard {
            pairing: root.pairing ?? ({})
            hideNames: root.hideNames
            typed: root.typed
            onAnswer: (accept, pin) => pairs.answer(accept, pin)
            onAsking: {
                root.pairStarted();
                Qt.callLater(focusField);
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
