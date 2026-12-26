import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"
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
        popouts: barPopouts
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

    // The bar's popout: which entry is open, and its window. Not named
    // `popouts`: inside the content components below, a card's own
    // `popouts` property would shadow that id (it read null).
    BarPopoutState {
        id: barPopouts
    }

    // The launcher at `bar` or `corner` takes the popout's place:
    // opening it closes a tray popout on this screen.
    Connections {
        target: Launcher
        function onShownChanged() {
            if (Launcher.shown && Launcher.screenName === (bar.screen?.name ?? "") && (Launcher.position === "bar" || Launcher.position === "corner"))
                barPopouts.close();
        }
    }

    BarPopout {
        screen: bar.screen
        controller: barPopouts
        barWindow: bar
        atRight: bar.atRight
        content: barPopouts.kind === "tray" ? trayMenu : barPopouts.kind === "indicator" ? indicatorPopout : barPopouts.kind === "home" ? homeMenu : barPopouts.kind === "connect" ? connectMenu : barPopouts.kind === "sharing" ? shareCard : barPopouts.kind === "privacy" ? privacyCard : barPopouts.kind === "battery" ? batteryCard : barPopouts.kind === "bluetooth" ? bluetoothCard : barPopouts.kind === "nextcloud" ? nextcloudCard : barPopouts.kind === "custom" ? customMenu : barPopouts.kind === "plugin" ? pluginPopout : null
    }

    // The share card goes with its chip: otherwise a share ending while
    // the card is pinned, or the pointer still on the chip as it goes,
    // leaves the card open.
    Connections {
        target: content
        function onSharingChipChanged() {
            if (content.sharingChip || barPopouts.kind !== "sharing")
                return;
            barPopouts.entryHovered = false;
            barPopouts.close();
        }
    }

    // The sharePrivacy key on this bar's screen: the chip pins its card
    // with the keyboard (nothing without a chip here).
    Connections {
        target: Sharing
        function onPrivacyKey(monitor: string) {
            if (monitor === (bar.screen?.name ?? "") && content.sharingChip)
                barPopouts.keyOpen("sharing");
        }
    }

    // The share card, the chip's hover.
    Component {
        id: shareCard
        SharingCard {
            pinned: barPopouts.pinned
            keys: barPopouts.data?.keys ?? false
            onCloseRequested: barPopouts.close()
        }
    }

    // The privacy entry's card (its hover); `data.share`: the entry shows a share.
    Component {
        id: privacyCard
        PrivacyCard {
            share: barPopouts.data?.share ?? false
            popouts: barPopouts
        }
    }

    // An indicator's popout, the file its node ships (`data`: {node, id,
    // popout}), with the bar's table for the item: Wi-Fi's is the status
    // pill's.
    function itemCfg(id: string): var {
        return bar.cfg[id] ?? (id === "wifi" ? bar.cfg.status : null) ?? null;
    }
    Component {
        id: indicatorPopout
        Loader {
            id: nodePopout
            readonly property real naturalWidth: item?.naturalWidth ?? implicitWidth
            // Reloads only when another item's popout takes the place.
            readonly property string what: {
                const d = barPopouts.data ?? {};
                return JSON.stringify([d.node ?? "", d.id ?? "", d.popout ?? ""]);
            }
            onWhatChanged: load()
            Component.onCompleted: load()
            function load(): void {
                const [node, id, popout] = JSON.parse(what);
                if (barPopouts.kind !== "indicator" || popout === "")
                    return;
                setSource(Router.nodeFile(node, popout), {
                    cfg: bar.itemCfg(id),
                    popouts: barPopouts
                });
            }
        }
    }

    // The status pill's Bluetooth popout (also the lone entry's).
    Component {
        id: bluetoothCard
        BluetoothCard {
            cfg: bar.cfg.status ?? null
            popouts: barPopouts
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
            controller: barPopouts
            pinned: barPopouts.pinned
        }
    }

    // The launcher's device row on this bar's screen: the entry pins its popout.
    Connections {
        target: Connect
        function onPopoutRequested(monitor: string) {
            if (monitor === "" || monitor === (bar.screen?.name ?? ""))
                barPopouts.keyOpen("connect");
        }
    }

    // A command module's popout (its name in `data`).
    Component {
        id: customMenu
        CustomMenu {
            name: barPopouts.data ?? ""
        }
    }

    // A QML plugin's popout slot (its name in `data`).
    Component {
        id: pluginPopout
        PluginPopout {
            name: barPopouts.data ?? ""
            monitor: bar.screen?.name ?? ""
            popouts: barPopouts
        }
    }

    // The Nextcloud entry's popout.
    Component {
        id: nextcloudCard
        NextcloudCard {
            popouts: barPopouts
        }
    }

    // The home popout, from the home package.
    Component {
        id: homeMenu
        HomePopoutContent {}
    }

    Component {
        id: trayMenu
        BarTrayMenu {
            item: barPopouts.data
            pinned: barPopouts.pinned
            trayCfg: bar.cfg.tray ?? null
            submenu: bar.cfg.tray?.submenu ?? "title"
            menuIcons: bar.cfg.tray?.menu_icons ?? "glyphs"
            tint: bar.cfg.tray?.tint ?? "spread"
            tintStrength: bar.cfg.tray?.tint_strength ?? 0.6
            serial: barPopouts.serial
            onCloseRequested: barPopouts.close()
        }
    }
}
