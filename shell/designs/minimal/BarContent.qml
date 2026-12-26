pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../modules/bluetooth"
import "../../contracts" as Contracts
import "../../modules/power"
import "../../modules/radios"
import "../../modules/plugins"
import "../../modules/privacy"
import "../../modules/sharing"
import "../../modules/bar/statusGroup.js" as Group
import "indicators.js" as Indicators
import "battery"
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
//   indicators:  indicator@1's state shown instead of the live one ({<node>:
//                {items}}; null = live), e.g. by the gallery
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
    readonly property var shownIndicators: indicators ?? indicator.state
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
    // The status pill's {bt, airplane, power} shown instead of the live
    // ones (null = live; gallery).
    property var statusFake: null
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

    // The status group (statusGroup.js): the shown entries next to
    // `status` share its pill.
    // Bumped when a slot's item comes, goes or hides (Repeater.itemAt isn't a binding).
    property int slotsRev: 0
    readonly property var grouping: {
        slotsRev;
        const shown = [];
        for (let i = 0; i < slots.count; i++)
            shown.push(slots.itemAt(i)?.visible ?? false);
        return Group.groups(body.cfg.entries ?? [], shown);
    }

    Contracts.Indicator {
        id: indicator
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
                sourceComponent: {
                    if (modelData === "workspaces")
                        return workspaces;
                    if (modelData === "tray" || modelData.startsWith("tray:"))
                        return tray;
                    if (modelData === "clock")
                        return clock;
                    if (modelData === "audio")
                        return indicatorEntry;
                    if (modelData === "modes")
                        return modes;
                    if (modelData === "weather")
                        return weather;
                    if (modelData === "home")
                        return AppAccounts.connects("home") ? homeConnect : home;
                    if (modelData === "connect")
                        return connect;
                    if (modelData === "privacy")
                        return privacy;
                    if (modelData === "sharing")
                        return sharing;
                    if (modelData === "battery")
                        return battery;
                    if (modelData === "status" || modelData === "wifi" || modelData === "bluetooth")
                        return status;
                    if (modelData === "nextcloud")
                        return nextcloud;
                    if (modelData.startsWith("custom:"))
                        return custom;
                    // plugin:<name>: its look's bar slot, else its
                    // program's value in the standard entry.
                    if (modelData.startsWith("plugin:"))
                        return Plugins.ownBar(modelData.slice(7)) ? plugin : custom;
                    // Any other item an indicator provider publishes.
                    if (Indicators.find(body.shownIndicators, modelData) !== null)
                        return indicatorEntry;
                    return spacer;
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
                    id: clock
                    BarClock {
                        cfg: body.cfg.clock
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
                        bt: body.statusFake?.bt ?? Bt.view
                        airplane: body.statusFake?.airplane ?? Radios.airplane
                        power: body.statusFake?.power ?? Power.info
                    }
                }
                Component {
                    id: battery
                    BatteryEntry {
                        popouts: body.popouts
                    }
                }
                Component {
                    id: weather
                    BarWeather {}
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
