pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/bluetooth"
import "../../../modules/network"
import "../../../modules/radios"
import "../blocks"

// The Bluetooth popout (166 BT1, 177 RA2), inside BarPopout: the airplane block,
// the Bluetooth switch, "Paired" (connected first; a row opens to Forget /
// Connect) and "Pair new" (found devices, unnamed ones last; Pair goes
// through the daemon's agent, its code shown large in a PairCard).
// Discovery runs while it is open (`[bar.status] discover`).
//   bt:       the Bluetooth state (default: live, Bt.view)
//   airplane, airplaneAvailable, wifiOn: shown instead of the live ones (gallery)
//   cfg:      the bar's [bar.status]
//   popouts:  the bar's BarPopoutState (null: the gallery)
//   opened:   a paired device's path opened (gallery)
ColumnLayout {
    id: root

    property var bt: Bt.view
    property bool airplane: Radios.airplane
    property bool airplaneAvailable: Radios.available
    property bool wifiOn: Wifi.view.enabled
    property var cfg: null
    property var popouts: null
    property string opened: ""

    readonly property real naturalWidth: Look.barPopoutMaxWidth - 2 * Look.padding
    readonly property var pairing: bt.pairing
    // The device being paired, when it is not among the found ones.
    readonly property bool pairingAlone: pairing !== null && !bt.found.some(d => d.path === pairing.path)

    spacing: Look.space.xs

    Component.onCompleted: if (popouts !== null && (cfg?.discover ?? true))
        Bt.discover(true)
    Component.onDestruction: if (popouts !== null)
        Bt.discover(false)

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
            // The code needs room and the pointer may wander: keep it open.
            if (root.popouts !== null)
                root.popouts.pin("bluetooth", "bluetooth", null, root.popouts.anchorY);
        }
    }

    AirplaneRow {
        Layout.fillWidth: true
        available: root.airplaneAvailable
        on: root.airplane
        wifiOn: root.wifiOn
        btOn: root.bt.enabled
    }

    RadioHeader {
        Layout.fillWidth: true
        title: "Bluetooth"
        checked: root.bt.enabled
        onToggled: Bt.setEnabled(!root.bt.enabled)
    }

    EmptyNote {
        visible: !root.bt.enabled
        Layout.fillWidth: true
        icon: "bluetooth_disabled"
        text: root.airplane ? "Off by airplane mode. Turn it on here for a headset on the plane; airplane mode stays on." : "Bluetooth is off"
    }

    SectionLabel {
        visible: root.bt.enabled && root.bt.paired.length > 0
        Layout.fillWidth: true
        text: "Paired"
    }
    Repeater {
        model: root.bt.enabled ? root.bt.paired : []

        DeviceItem {
            required property var modelData
            Layout.fillWidth: true
            device: modelData
            open: root.opened === modelData.path
            onPicked: root.opened = root.opened === modelData.path ? "" : modelData.path
            onAct: what => root.act(modelData, what)
        }
    }

    SectionLabel {
        visible: root.bt.enabled
        Layout.fillWidth: true
        text: "Pair new"
        busyText: "Searching…"
        glyph: "bluetooth_searching"
        busy: root.bt.discovering
        spin: false
        onClicked: Bt.discover(true)
    }
    PairCard {
        visible: root.bt.enabled && root.pairingAlone
        Layout.fillWidth: true
        pairing: root.pairing ?? ({})
        onAnswer: accept => Bt.answer(accept)
    }
    Repeater {
        model: root.bt.enabled ? root.bt.found : []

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
                    onAct: what => root.act(slot.modelData, what)
                }
            }
            Component {
                id: pairCard
                PairCard {
                    pairing: root.pairing
                    onAnswer: accept => Bt.answer(accept)
                }
            }
        }
    }
    Label {
        visible: root.bt.enabled && root.bt.found.length === 0 && !root.pairingAlone
        Layout.fillWidth: true
        Layout.leftMargin: Look.space.xs
        Layout.bottomMargin: Look.space.xs
        role: "caption"
        color: Theme.onSurfaceVariant
        text: root.bt.discovering ? "Looking for devices in pairing mode" : "Nothing new nearby"
    }
}
