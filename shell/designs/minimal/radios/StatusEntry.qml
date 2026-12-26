import QtQuick
import ".."
import "../../../contracts" as Contracts
import "../indicators.js" as Indicators
import "../../../modules/bluetooth"
import "../../../modules/power"
import "../../../modules/radios"
import "../battery"
import "../blocks"
import "glyphs.js" as G

// The bar's `status` entry (166 NW3, 177 RA2): Wi-Fi, Bluetooth and the
// battery in one pill, each its own popout. A glyph without its hardware
// (no Wi-Fi card, no adapter, no battery) takes no space; a radio that is
// off stays, dimmed. Empty (no layout space) when none shows: a desktop
// is unchanged. The `wifi` and `bluetooth` entries are one slot of it on
// their own.
//   icons:    which glyphs, in order ("wifi", "bluetooth", "battery")
//   pill:     draw the pill (false: the lone `wifi` / `bluetooth` entries)
//   grouped:  in the bar's status group, whose pill pads it (no own padding)
//   popouts:  the bar's BarPopoutState (null: none, e.g. the gallery)
//   indicators: indicator@1's state (the Wi-Fi item; default: live)
//   bt, airplane, power: shown instead of the live ones (gallery)
Item {
    id: root

    property var icons: ["wifi", "bluetooth", "battery"]
    property bool pill: true
    property bool grouped: false
    property var popouts: null
    property var indicators: live.state
    property var bt: Bt.view
    property bool airplane: Radios.airplane
    property var power: Power.info

    readonly property var wifi: Indicators.find(indicators, "wifi")
    readonly property var btLook: G.bluetooth(bt)
    readonly property bool hasBattery: power?.present ?? false
    // A string, so the slots are rebuilt only when they change, not on every
    // Wi-Fi patch (a rebuilt slot under the pointer would close its popout).
    readonly property string shownKey: G.shown(icons, wifi !== null, bt, hasBattery).join(",")
    readonly property var shown: shownKey === "" ? [] : shownKey.split(",")
    readonly property bool empty: shown.length === 0

    Contracts.Indicator {
        id: live
    }

    implicitWidth: Look.barPillWidth
    implicitHeight: body.implicitHeight

    Pill {
        id: body
        visible: !root.empty
        anchors.horizontalCenter: parent.horizontalCenter
        padding: root.grouped ? 0 : Look.barWsGap
        spacing: Look.barWsGap
        color: root.pill ? Look.surfaceColor("high") : "transparent"

        Repeater {
            model: root.shown

            Loader {
                required property string modelData
                sourceComponent: modelData === "wifi" ? wifiSlot : modelData === "bluetooth" ? btSlot : batterySlot
            }
        }
    }

    Component {
        id: wifiSlot
        BarIndicator {
            item: root.wifi
            cfg: null
            popouts: root.popouts
            plain: true
        }
    }
    Component {
        id: btSlot
        RadioSlot {
            kind: "bluetooth"
            popouts: root.popouts
            glyph: root.btLook?.glyph ?? ""
            tone: root.btLook?.tone ?? "idle"
            label: G.bluetoothLabel(root.bt, root.airplane)
        }
    }
    Component {
        id: batterySlot
        BatteryEntry {
            width: Look.barWsSlot
            height: Look.barWsSlot
            popouts: root.popouts
            info: root.power
        }
    }
}
