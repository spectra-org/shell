import QtQuick
import "../../../core"
import "../../../contracts" as Contracts
import "../../../modules/settings"
import ".."
import "../blocks"
import "../panels"
import "../displays"

// The settings window's content (178): WV1's frame filling the window, the
// grouped rail with its search, the page's header and band. Wi-Fi and
// Bluetooth are the shared panels with their radio's switch in the header;
// Fingerprints its own page on FingerprintPanel; each app's accounts page
// embedded (AE), the vault's a link to it; Devices (Connect's pairing). A page drives the action row (hasMain,
// mainText, …, extraText, …) like the welcome's panels.
FocusScope {
    id: root

    readonly property var words: Settings.words(Settings.page)
    // The search field (the gallery types into it).
    readonly property var search: frame.railItem?.field ?? null
    readonly property var pageItem: frame.pageItem
    readonly property bool shown: Settings.open

    Contracts.Network {
        id: network
    }
    Contracts.Bluetooth {
        id: bt
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier) && root.search) {
            root.search.forceActiveFocus();
            event.accepted = true;
        }
    }

    PanelFrame {
        id: frame
        windowed: true
        icon: root.words.icon
        title: root.words.title
        text: root.words.sub
        rail: Component {
            SettingsRail {}
        }
        page: {
            switch (Settings.page) {
            case "wifi":
                return wifi;
            case "bluetooth":
                return bluetooth;
            case "fingerprints":
                return fingerprints;
            case "devices":
                return devices;
            case "vault":
                return vault;
            case "displays":
                return displays;
            case "plugins":
                return plugins;
            default:
                return accounts;
            }
        }
        switchShown: Settings.page === "wifi" || Settings.page === "bluetooth" && bt.state.present
        switchOn: Settings.page === "wifi" ? network.state.enabled : bt.state.enabled
        onSwitched: {
            if (Settings.page === "wifi")
                network.setEnabled(!network.state.enabled);
            else
                bt.setEnabled(!bt.state.enabled);
        }
        backShown: false
        skipShown: false
        mainText: root.pageItem?.hasMain === true ? root.pageItem.mainText : ""
        mainIcon: root.pageItem?.hasMain === true ? root.pageItem.mainIcon : ""
        mainEnabled: root.pageItem?.hasMain === true ? root.pageItem.mainEnabled : false
        extraText: root.pageItem?.extraText ?? ""
        hint: root.pageItem?.hint ?? ""
        lead: root.pageItem?.lead ?? null
        extraIcon: root.pageItem?.extraIcon ?? ""
        onMain: if (root.pageItem?.hasMain === true)
            root.pageItem.main()
        onExtra: root.pageItem?.extra()
    }

    // A page's sheet (an app's add / sign-in steps) over the whole frame:
    // its own buttons are the only ones; the scrim takes the clicks.
    Item {
        anchors.fill: frame
        visible: sheetLoader.active

        Rectangle {
            anchors.fill: parent
            color: Theme.scrim
            opacity: 0.45

            MouseArea {
                anchors.fill: parent
            }
        }
        Surface {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.min(PanelLook.sheet, parent.width - Look.space.xxl)
            level: "normal"
            floating: true
            radius: 0

            Rectangle {
                width: Look.stroke.hairline
                height: parent.height
                color: Theme.outlineVariant
            }
            Loader {
                id: sheetLoader
                anchors.fill: parent
                anchors.margins: Look.space.xl
                active: (root.pageItem?.sheet ?? null) !== null
                sourceComponent: root.pageItem?.sheet ?? null
            }
        }
    }

    Component {
        id: accounts
        SettingsAccounts {
            app: Settings.page
        }
    }
    Component {
        id: devices
        SettingsDevices {}
    }
    Component {
        id: vault
        SettingsVault {}
    }
    Component {
        id: displays
        DisplaysPage {}
    }
    Component {
        id: plugins
        SettingsPlugins {}
    }
    Component {
        id: wifi
        WifiPanel {
            full: true
            active: root.shown
            hideNames: Settings.sharing
        }
    }
    Component {
        id: bluetooth
        BluetoothPanel {
            active: root.shown
            hideNames: Settings.sharing
        }
    }
    Component {
        id: fingerprints
        SettingsFingerprints {
            active: root.shown
        }
    }
}
