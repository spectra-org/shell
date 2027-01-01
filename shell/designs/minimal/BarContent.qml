pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../contracts" as Contracts
import "../../modules/plugins"
import "../../modules/privacy"
import "../../modules/sharing"
import "../../platform"
import "../../contracts/views.js" as Shipped
import "../../modules/bar/statusGroup.js" as Group
import "indicators.js" as Indicators
import "radios"
import "blocks"
import "apps"
import "home"
import "phone"
import "cloudsync"
import "privacy"
import "sharing"
import "plugins"

// The vertical bar's body: its surface and the configured
// entries top to bottom. Bar is the window around it (flush or floating).
//   cfg:         the resolved Bar JSON for this screen
//   monitorName: this screen's name (workspaces)
//   popouts:     the bar's BarPopoutState (null: no popouts, e.g. gallery)
//   indicators:  indicator@1 providers shown instead of the live ones ({<node>:
//                {items}}; null = live), e.g. by the gallery
//   indicatorFake: an indicator@1 fake scenario beside them ("weather"; the
//                gallery)
//   trayItems:   tray items shown instead of the live ones (null = live)
//   workspaceSlots, workspaceSpecial: shown instead of the live workspaces
//                when set (null = live), e.g. by the gallery
//   modes:       the active modes (default: live)
//   shareLook:   the share indicator on this bar: "chip" (in the modes
//                entry, else at the bar's end), "bar" (the bar in
//                errorContainer), "tab" or "" (default: live)
Surface {
    id: body

    required property var cfg
    property string monitorName: ""
    property var popouts: null
    property var indicators: null
    property string indicatorFake: ""
    readonly property var shownIndicators: indicators ? Object.assign({}, indicator.state, indicators) : indicator.state
    property var workspaceSlots: null
    property var workspaceSpecial: null
    // Shared workspaces ({ids, specials}) and their mark shown instead of the
    // live ones (gallery).
    property var workspaceMarks: null
    property string workspaceMark: ""
    property var trayItems: null
    // The privacy entry's {micApps, micBlocked, cameraApps, shareShown} shown instead of
    // the live ones (null = live; gallery).
    property var privacyFake: null
    property var modes: Daemon.state?.modes ?? []
    property string shareLook: Sharing.lookOn(monitorName)
    readonly property bool hasModes: (cfg?.entries ?? []).indexOf("modes") >= 0
    // The "sharing" entry places the chip; without it the chip
    // takes the modes glyph's place, else the bar's end.
    readonly property bool hasSharing: (cfg?.entries ?? []).indexOf("sharing") >= 0
    // The "privacy" entry holds the chip too, unless "sharing" places it.
    readonly property bool hasPrivacy: (cfg?.entries ?? []).indexOf("privacy") >= 0
    readonly property bool sharingChip: shareLook === "chip" && modes.indexOf("sharing") >= 0
    // "bar": the whole bar takes errorContainer while sharing.
    readonly property color fill: shareLook === "bar" ? Theme.errorContainer : Look.surfaceColor(level)
    // A dock on this edge takes over these fillets: "top", "bottom",
    // "both" or "" (the corners stay square there; the dock draws them).
    property string dockJoin: ""
    readonly property bool joinTop: dockJoin === "top" || dockJoin === "both"
    readonly property bool joinBottom: dockJoin === "bottom" || dockJoin === "both"

    // filled: surfaceContainer, flat: surfaceContainerLowest, outlined: surface + border.
    level: Look.barLevel
    radius: Look.barFloating ? Look.radiusFull : 0
    // Corners "round" or "all": a flush bar is drawn by the JoinedShape below, its
    // own fill stays clear so the colour is laid once. The window is
    // Look.barFillet wider on the screen side.
    readonly property bool rounded: !Look.barFloating && (cfg.corners ?? "all") !== "square"
    readonly property bool atRight: cfg.position === "right"
    // "all": the screen corners away from the bar too (Bar.qml, windows).
    readonly property bool screenCorners: !Look.barFloating && (cfg.corners ?? "all") === "all"
    color: rounded ? "transparent" : fill

    // The groups (statusGroup.js): a layout group's shown entries, and the
    // shown entries next to `status`, share a pill.
    // Bumped when a slot's item comes, goes or hides (Repeater.itemAt isn't a binding).
    property int slotsRev: 0
    readonly property var grouping: {
        slotsRev;
        const shown = [];
        for (let i = 0; i < slots.count; i++)
            shown.push(slots.itemAt(i)?.visible ?? false);
        return Group.groups(body.cfg.entries ?? [], shown, body.cfg.groups ?? []);
    }

    Contracts.Indicator {
        id: indicator
        fake: body.indicatorFake
    }

    // The views the nodes ship (views@1; the shipped ones while the router
    // is absent): an entry naming one that fits the bar loads it.
    Contracts.Views {
        id: views
    }
    // An entry `<view>:<arg>` is that view with an argument (`tray:chat`).
    function viewId(entry: string): string {
        return entry.split(":")[0];
    }
    function barView(entry: string): bool {
        const id = viewId(entry);
        const e = views.absent ? Shipped.shipped[id] : views.state.views?.[id];
        return (e?.fits ?? []).indexOf("bar") >= 0;
    }
    // An entry nothing fills (no node ships it, a typo): said once, after the
    // providers had time to publish.
    property var warned: ({})
    function unfilled(entry: string): void {
        if (warned[entry])
            return;
        warned[entry] = true;
        console.warn("bar: nothing fills the entry \"" + entry + "\" (no indicator or view with that id)");
    }

    // The design's own entries, until they are nodes too (198): the name of
    // the delegate's component, "" for the rest, which take the one path for
    // every node.
    function special(entry: string): string {
        if (entry === "workspaces")
            return "workspaces";
        if (entry === "tray" || entry.startsWith("tray:"))
            return "tray";
        if (entry === "modes")
            return "modes";
        if (entry === "home")
            return AppAccounts.connects("home") ? "homeConnect" : "home";
        if (entry === "connect")
            return "connect";
        if (entry === "privacy")
            return "privacy";
        if (entry === "sharing")
            return "sharing";
        if (entry === "status" || entry === "wifi" || entry === "bluetooth")
            return "status";
        if (entry === "nextcloud")
            return "nextcloud";
        if (entry.startsWith("custom:"))
            return "custom";
        // plugin:<name>: its look's bar slot, else its program's value in
        // the standard entry.
        if (entry.startsWith("plugin:"))
            return Plugins.ownBar(entry.slice(7)) ? "plugin" : "custom";
        return "";
    }

    JoinedShape {
        visible: body.rounded
        x: body.atRight ? -Look.barFillet : 0
        width: body.width + Look.barFillet
        height: body.height
        bx: body.atRight ? Look.barFillet : 0
        by: 0
        bw: body.width
        bh: body.height
        fillet: Look.barFillet
        color: body.fill
        tl: body.atRight && !body.joinTop ? "left" : "square"
        bl: body.atRight && !body.joinBottom ? "left" : "square"
        tr: body.atRight || body.joinTop ? "square" : "right"
        br: body.atRight || body.joinBottom ? "square" : "right"
    }

    // The groups' pills, under the entries.
    BarGroupPills {
        anchors.fill: parent
        anchors.topMargin: Look.barPadding
        anchors.bottomMargin: anchors.topMargin
        groups: body.grouping.groups
        slots: slots
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: Look.barPadding
        anchors.bottomMargin: anchors.topMargin
        spacing: Look.barGap

        Repeater {
            id: slots
            model: body.cfg.entries
            onItemAdded: body.slotsRev++
            onItemRemoved: body.slotsRev++

            Loader {
                id: slot
                required property string modelData
                required property int index
                readonly property var place: body.grouping.per[index] ?? ({
                        grouped: false,
                        joined: false,
                        first: false,
                        last: false
                    })

                Layout.fillWidth: true
                // In a group the entries sit as close as the pill's glyphs.
                Layout.topMargin: place.joined ? Look.barWsGap - Look.barGap : place.first ? Look.barWsGap : 0
                // The pill's padding after its last glyph.
                Layout.bottomMargin: place.last ? Look.barWsGap : 0
                Layout.fillHeight: modelData === "spacer"
                // Hidden entries (an empty tray, no modes) take no layout space.
                visible: !(item?.empty ?? false)
                onVisibleChanged: body.slotsRev++
                // Four ways in: the spacer keyword, an item an indicator
                // provider publishes (the design draws it), a view a node
                // ships for the bar (view@1), or nothing (warned); the
                // design's own entries first, until they are nodes.
                readonly property var specials: ({
                        workspaces: workspaces,
                        tray: tray,
                        modes: modes,
                        home: home,
                        homeConnect: homeConnect,
                        connect: connect,
                        privacy: privacy,
                        sharing: sharing,
                        status: status,
                        nextcloud: nextcloud,
                        custom: custom,
                        plugin: plugin
                    })
                sourceComponent: {
                    if (modelData === "spacer")
                        return spacer;
                    const own = body.special(modelData);
                    if (own !== "")
                        return specials[own];
                    // Data before views: an id both names shows the item.
                    if (Indicators.find(body.shownIndicators, modelData) !== null)
                        return indicatorEntry;
                    if (body.barView(modelData))
                        return viewEntry;
                    return unfilled;
                }

                Component {
                    id: unfilled
                    // No layout space; said once if it stays unfilled.
                    Item {
                        readonly property bool empty: true
                        Timer {
                            interval: 5000
                            running: true
                            onTriggered: body.unfilled(slot.modelData)
                        }
                    }
                }

                Component {
                    id: spacer
                    Item {}
                }
                Component {
                    id: workspaces
                    BarWorkspaces {
                        monitorName: body.monitorName
                        slotsOverride: body.workspaceSlots
                        specialOverride: body.workspaceSpecial
                        marksOverride: body.workspaceMarks
                        markOverride: body.workspaceMark
                        cfg: body.cfg.workspaces
                    }
                }
                Component {
                    id: tray
                    BarTray {
                        entry: slot.modelData
                        cfg: body.cfg.tray
                        popouts: body.popouts
                        items: body.trayItems
                    }
                }
                Component {
                    id: viewEntry
                    ViewSlot {
                        view: slot.modelData
                        slot: "bar"
                        cfg: body.cfg[body.viewId(slot.modelData)] ?? null
                        popouts: body.popouts
                        monitor: body.monitorName
                    }
                }
                Component {
                    id: indicatorEntry
                    // Empty (no layout space) until its provider publishes it.
                    Item {
                        readonly property var it: Indicators.find(body.shownIndicators, slot.modelData)
                        readonly property bool empty: it === null
                        implicitHeight: shown.item?.implicitHeight ?? 0

                        Loader {
                            id: shown
                            width: parent.width
                            active: parent.it !== null
                            sourceComponent: BarIndicator {
                                item: shown.parent.it
                                cfg: body.cfg[slot.modelData] ?? null
                                popouts: body.popouts
                                plain: slot.place.grouped
                            }
                        }
                    }
                }
                Component {
                    id: modes
                    BarModes {
                        // A "sharing" entry has the chip: no second sign here.
                        // A "sharing" or "privacy" entry has the chip: no second sign here.
                        modes: (body.hasSharing || body.hasPrivacy) && body.sharingChip ? body.modes.filter(m => m !== "sharing") : body.modes
                        shareLook: body.shareLook
                        popouts: body.popouts
                    }
                }
                Component {
                    id: sharing
                    // The chip where the entries put it; empty (no
                    // layout space) unless the chip shows on this bar.
                    SharingChip {
                        readonly property bool empty: !body.sharingChip
                        popouts: body.popouts
                    }
                }
                Component {
                    id: privacy
                    PrivacyEntry {
                        show: body.cfg.privacy?.show ?? "used"
                        share: body.sharingChip && !body.hasSharing
                        popouts: body.popouts
                        micApps: body.privacyFake?.micApps ?? Privacy.micApps
                        micBlocked: body.privacyFake?.micBlocked ?? Privacy.micBlocked
                        cameraApps: body.privacyFake?.cameraApps ?? Privacy.cameraApps
                        shareShown: body.privacyFake?.shareShown
                        pulse: body.privacyFake === null
                    }
                }
                Component {
                    id: status
                    // `wifi` and `bluetooth`: one glyph of the pill, without the pill.
                    StatusEntry {
                        icons: slot.modelData === "status" ? (body.cfg.status?.icons ?? ["wifi", "bluetooth", "battery"]) : [slot.modelData]
                        pill: slot.modelData === "status" && !slot.place.grouped
                        grouped: slot.place.grouped
                        popouts: body.popouts
                        indicators: body.shownIndicators
                    }
                }
                Component {
                    id: home
                    HomeBarEntry {
                        popouts: body.popouts
                    }
                }
                Component {
                    id: connect
                    ConnectBarEntry {
                        popouts: body.popouts
                        ground: slot.place.grouped ? Look.surfaceColor("high") : Look.surfaceColor(body.level)
                        box: slot.place.grouped ? Look.barWsSlot : Look.barPillWidth
                    }
                }
                Component {
                    id: homeConnect
                    AppConnectEntry {
                        app: "home"
                    }
                }
                Component {
                    id: custom
                    CustomEntry {
                        name: slot.modelData.slice(7)
                        popouts: body.popouts
                    }
                }
                Component {
                    id: plugin
                    PluginEntry {
                        name: slot.modelData.slice(7)
                        monitor: body.monitorName
                        popouts: body.popouts
                    }
                }
                Component {
                    id: nextcloud
                    NextcloudEntry {
                        show: body.cfg.nextcloud?.show ?? "active"
                        popouts: body.popouts
                        plain: slot.place.grouped
                    }
                }
            }
        }

        // The chip on a bar without the modes and sharing entries: a share
        // never goes unseen.
        SharingChip {
            Layout.alignment: Qt.AlignHCenter
            visible: body.sharingChip && !body.hasModes && !body.hasSharing && !body.hasPrivacy
            popouts: body.popouts
        }
    }
}
