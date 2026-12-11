import QtQuick
import "../../../core"
import "../../../modules/bluetooth"
import "../../../modules/network"
import "../../../modules/settings"
import ".."
import "../blocks"
import "../panels"

// The settings window's content (178): WV1's frame filling the window, the
// grouped rail with its search, the page's header and band. Wi-Fi and
// Bluetooth are the shared panels with their radio's switch in the header;
// Fingerprints its own page on FingerprintPanel; the rest placeholders
// until their steps are built. A page drives the action row (hasMain,
// mainText, …, extraText, …) like the welcome's panels.
FocusScope {
    id: root

    readonly property var words: Settings.words(Settings.page)
    // The search field (the gallery types into it).
    readonly property var search: frame.railItem?.field ?? null
    readonly property var pageItem: frame.pageItem
    readonly property bool shown: Settings.open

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
            default:
                return placeholder;
            }
        }
        switchShown: Settings.page === "wifi" || Settings.page === "bluetooth" && Bt.view.present
        switchOn: Settings.page === "wifi" ? Wifi.view.enabled : Bt.view.enabled
        onSwitched: {
            if (Settings.page === "wifi")
                Wifi.setEnabled(!Wifi.view.enabled);
            else
                Bt.setEnabled(!Bt.view.enabled);
        }
        backShown: false
        skipShown: false
        mainText: root.pageItem?.hasMain === true ? root.pageItem.mainText : ""
        mainIcon: root.pageItem?.hasMain === true ? root.pageItem.mainIcon : ""
        mainEnabled: root.pageItem?.hasMain === true ? root.pageItem.mainEnabled : false
        extraText: root.pageItem?.extraText ?? ""
        extraIcon: root.pageItem?.extraIcon ?? ""
        onMain: if (root.pageItem?.hasMain === true)
            root.pageItem.main()
        onExtra: root.pageItem?.extra()
    }

    Component {
        id: placeholder
        SettingsPlaceholder {
            icon: root.words.icon
        }
    }
    Component {
        id: wifi
        WifiPanel {
            full: true
            active: root.shown
        }
    }
    Component {
        id: bluetooth
        BluetoothPanel {
            active: root.shown
        }
    }
    Component {
        id: fingerprints
        SettingsFingerprints {
            active: root.shown
        }
    }
}
