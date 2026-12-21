import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../modules/launcher"
import "../../modules/dock"
import "../../modules/phone"
import "../../modules/sharing"
import "battery"
import "radios"
import "home"
import "phone"
import "privacy"
import "cloudsync"
import "sharing"
import "plugins"

// Vertical bar, one per screen: the body (BarContent). Reserves its
// width. Flush to the edge, or (Look.barFloating) a rounded island
// Look.barMargin off the edges: the window stays anchored and its exclusive
// zone covers the margin too. Beside it: the bar popout, its own
// window, opened by the entries through `popouts` (tray, audio).
PanelWindow {
    id: bar

    // The resolved Bar JSON for this screen.
    required property var cfg
    readonly property bool atRight: cfg.position === "right"

    anchors {
        top: true
        bottom: true
        left: !bar.atRight
        right: bar.atRight
    }
    // Corners "round": Look.barFillet wider on the screen side for the
    // fillets; they reserve no space and take no input (the mask is the body).
    implicitWidth: Look.barWidth + 2 * Look.barMargin + (content.rounded ? Look.barFillet : 0)
    exclusiveZone: Look.barWidth + 2 * Look.barMargin
    mask: content.rounded ? bodyMask : null
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "spectra-bar"
    color: "transparent"

    Region {
        id: bodyMask
        item: content
    }

    BarContent {
        id: content
        anchors {
            top: parent.top
            bottom: parent.bottom
            left: bar.atRight ? undefined : parent.left
            right: bar.atRight ? parent.right : undefined
            margins: Look.barMargin
        }
        width: Look.barWidth
        cfg: bar.cfg
        monitorName: bar.screen?.name ?? ""
        popouts: popouts
        // A dock on the bar's edge draws the bar's fillets at its outer corners.
        dockJoin: Dock.joinOf(bar.screen?.name ?? "", bar.atRight ? "right" : "left")
    }

    // Corners "all": the two screen corners away from the bar.
    ScreenCorner {
        screen: bar.screen
        visible: content.screenCorners
        atTop: true
        atRight: !bar.atRight
    }

    ScreenCorner {
        screen: bar.screen
        visible: content.screenCorners
        atTop: false
        atRight: !bar.atRight
    }

    // The bar's popout: which entry is open, and its window.
    BarPopoutState {
        id: popouts
    }

    // The launcher at `bar` or `corner` takes the popout's place:
    // opening it closes a tray popout on this screen.
    Connections {
        target: Launcher
        function onShownChanged() {
            if (Launcher.shown && Launcher.screenName === (bar.screen?.name ?? "") && (Launcher.position === "bar" || Launcher.position === "corner"))
                popouts.close();
        }
    }

    BarPopout {
        screen: bar.screen
        controller: popouts
        barWindow: bar
        atRight: bar.atRight
        content: popouts.kind === "tray" ? trayMenu : popouts.kind === "audio" ? audioMenu : popouts.kind === "home" ? homeMenu : popouts.kind === "connect" ? connectMenu : popouts.kind === "sharing" ? shareCard : popouts.kind === "privacy" ? privacyCard : popouts.kind === "battery" ? batteryCard : popouts.kind === "wifi" ? wifiCard : popouts.kind === "bluetooth" ? bluetoothCard : popouts.kind === "nextcloud" ? nextcloudCard : popouts.kind === "custom" ? customMenu : popouts.kind === "plugin" ? pluginPopout : null
    }

    // The share card goes with its chip: otherwise a share ending while
    // the card is pinned, or the pointer still on the chip as it goes,
    // leaves the card open.
    Connections {
        target: content
        function onSharingChipChanged() {
            if (content.sharingChip || popouts.kind !== "sharing")
                return;
            popouts.entryHovered = false;
            popouts.close();
        }
    }

    // The sharePrivacy key on this bar's screen: the chip pins its card
    // with the keyboard (nothing without a chip here).
    Connections {
        target: Sharing
        function onPrivacyKey(monitor: string) {
            if (monitor === (bar.screen?.name ?? "") && content.sharingChip)
                popouts.keyOpen("sharing");
        }
    }

    // The share card, the chip's hover.
    Component {
        id: shareCard
        SharingCard {
            pinned: popouts.pinned
            keys: popouts.data?.keys ?? false
            onCloseRequested: popouts.close()
        }
    }

    // The privacy entry's card (its hover); `data.share`: the entry shows a share.
    Component {
        id: privacyCard
        PrivacyCard {
            share: popouts.data?.share ?? false
            popouts: popouts
        }
    }

    // The status pill's Wi-Fi and Bluetooth popouts (also the lone entries').
    Component {
        id: wifiCard
        WifiCard {
            cfg: bar.cfg.status ?? null
            popouts: popouts
        }
    }
    Component {
        id: bluetoothCard
        BluetoothCard {
            cfg: bar.cfg.status ?? null
            popouts: popouts
        }
    }

    // The battery entry's popout.
    Component {
        id: batteryCard
        BatteryCard {}
    }

    // The connect menu (175).
    Component {
        id: connectMenu
        ConnectPopoutContent {
            controller: popouts
            pinned: popouts.pinned
        }
    }

    // The launcher's device row on this bar's screen: the entry pins its popout.
    Connections {
        target: Connect
        function onPopoutRequested(monitor: string) {
            if (monitor === "" || monitor === (bar.screen?.name ?? ""))
                popouts.keyOpen("connect");
        }
    }

    // A command module's popout (its name in `data`).
    Component {
        id: customMenu
        CustomMenu {
            name: popouts.data ?? ""
        }
    }

    // A QML plugin's popout slot (its name in `data`).
    Component {
        id: pluginPopout
        PluginPopout {
            name: popouts.data ?? ""
            monitor: bar.screen?.name ?? ""
            popouts: popouts
        }
    }

    // The Nextcloud entry's popout.
    Component {
        id: nextcloudCard
        NextcloudCard {
            popouts: popouts
        }
    }

    // The home popout, from the home package.
    Component {
        id: homeMenu
        HomePopoutContent {}
    }

    Component {
        id: audioMenu
        BarAudioMenu {
            cfg: bar.cfg.audio
        }
    }

    Component {
        id: trayMenu
        BarTrayMenu {
            item: popouts.data
            pinned: popouts.pinned
            trayCfg: bar.cfg.tray ?? null
            submenu: bar.cfg.tray?.submenu ?? "title"
            menuIcons: bar.cfg.tray?.menu_icons ?? "glyphs"
            tint: bar.cfg.tray?.tint ?? "spread"
            tintStrength: bar.cfg.tray?.tint_strength ?? 0.6
            serial: popouts.serial
            onCloseRequested: popouts.close()
        }
    }
}
