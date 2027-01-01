pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../core"
import "../../contracts" as Contracts
import "../../modules/plugins"
import "../../modules/sharing"
import "../../platform"
import "../../modules/bar/statusGroup.js" as Group
import "indicators.js" as Indicators
import "bar/barShare.js" as Share
import "radios"
import "bar"
import "blocks"
import "sharing"
import "plugins"

// The vertical bar's body: its surface and the configured
// entries top to bottom. Bar is the window around it (flush or floating).
//   cfg:         the resolved Bar JSON for this screen
//   monitorName: this screen's name (the views that declare `monitor`)
//   popouts:     the bar's BarPopoutState (null: no popouts, e.g. gallery)
//   indicators:  indicator@1 providers shown instead of the live ones ({<node>:
//                {items}}; null = live), e.g. by the gallery
//   indicatorFake: an indicator@1 fake scenario beside them ("weather"; the
//                gallery)
//   modes:       the active modes, for the share chip (default: live; the
//                modes pill is the modes node's view)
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
    // {contract: scenario} the views run against instead of the router (the
    // gallery: privacy@1 per bar).
    property var viewFakes: null
    property var modes: Daemon.state?.modes ?? []
    property string shareLook: Sharing.lookOn(monitorName)
    // Which entry shows the share chip (barShare.js).
    readonly property string shareAt: Share.at(cfg?.entries, shareLook, modes)
    readonly property bool sharingChip: shareAt !== ""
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

    BarEntryLookup {
        id: lookup
    }

    // The design's own entries, until they are nodes too (198): the name of
    // the delegate's component, "" for the rest, which take the one path for
    // every node.
    function special(entry: string): string {
        if (entry === "status" || entry === "wifi" || entry === "bluetooth")
            return "status";
        if (entry.startsWith("custom:"))
            return "custom";
        // plugin:<name>: its look's bar slot, else its program's value in
        // the standard entry.
        if (entry.startsWith("plugin:"))
            return Plugins.ownBar(entry.slice(7)) ? "plugin" : "custom";
        return "";
    }

    BarShape {
        body: body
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
                        status: status,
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
                    if (lookup.barView(modelData))
                        return viewEntry;
                    return unfilled;
                }

                Component {
                    id: unfilled
                    BarUnfilledEntry {
                        entry: slot.modelData
                        lookup: lookup
                    }
                }
                Component {
                    id: spacer
                    Item {}
                }
                Component {
                    id: viewEntry
                    ViewSlot {
                        view: slot.modelData
                        slot: "bar"
                        cfg: body.cfg[lookup.viewId(slot.modelData)] ?? null
                        popouts: body.popouts
                        monitor: body.monitorName
                        grouped: slot.place.grouped
                        fakes: body.viewFakes
                        host: ({
                                shareLook: body.shareLook,
                                shareAt: body.shareAt
                            })
                    }
                }
                Component {
                    id: indicatorEntry
                    BarIndicatorEntry {
                        entry: slot.modelData
                        items: body.shownIndicators
                        cfg: body.cfg[slot.modelData] ?? null
                        popouts: body.popouts
                        plain: slot.place.grouped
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
            }
        }

        // The chip on a bar without the modes and sharing entries: a share
        // never goes unseen.
        SharingChip {
            Layout.alignment: Qt.AlignHCenter
            visible: body.shareAt === "end"
            popouts: body.popouts
        }
    }
}
