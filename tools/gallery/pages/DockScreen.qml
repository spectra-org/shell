import QtQuick
import "../shell/core"
import "../shell/designs/minimal"
import "../shell/designs/minimal/blocks"
import "../shell/modules/bar"
import "fakeItems.js" as Items
import "../shell/modules/calendar"
import "../shell/modules/dock"

// A fake screen for the dock pages: a bar (optional) and a dock
// (WidgetDockBody) placed as their windows would be, and one tiled window
// in the space left (the reserved strips are what it leaves out). The
// label names the case and, when a section doesn't fit, what floats.
//   label, screenW, screenH: the case and the fake screen's size
//   edge:     the dock's edge
//   sections: Dock.column() entries
//   bar:      "left" | "right" | "" (none)
//   corners:  the bar's corners
//   player:   the media section's player
//   players:  the media section's players (default: none but `player`)
//   separate: [dock] separate
//   opened:   spectra:dock was pressed (a retracting dock is open; the
//             retracting and the zone come from the state, Dock)
Column {
    id: c

    property string label: ""
    property int screenW: 760
    property int screenH: 760
    property string edge: "right"
    property var sections: []
    property string bar: "left"
    property string corners: "all"
    property var player: null
    property var players: player ? [player] : []
    property string separate: "spaced"
    property string calendarView: Calendar.collapsedView
    property bool opened: false

    readonly property bool shown: !Dock.retracts("DP-1") || opened
    readonly property real dockZone: shown && Dock.reserves("DP-1") ? dock.zoneWidth : 0

    readonly property bool merged: bar === edge
    readonly property real barReserve: bar === "" ? 0 : Look.barWidth + 2 * Look.barMargin
    readonly property var floats: sections.map(s => s.group).filter(g => !dock.fitting.includes(g))

    spacing: Look.space.sm

    Text {
        text: c.label + (c.floats.length > 0 ? "  ·  floats: " + c.floats.join(", ") : "")
        color: Theme.onSurfaceVariant
        font.pixelSize: 12
    }

    Rectangle {
        id: screen
        width: c.screenW
        height: c.screenH
        color: Theme.tertiaryContainer
        clip: true

        // The tiled window: the screen minus both reserved strips, a gap.
        Rectangle {
            readonly property real leftZone: (c.bar === "left" ? c.barReserve : 0) + (c.edge === "left" ? c.dockZone : 0)
            readonly property real rightZone: (c.bar === "right" ? c.barReserve : 0) + (c.edge === "right" ? c.dockZone : 0)
            x: leftZone + Look.space.md
            y: Look.space.md
            width: screen.width - leftZone - rightZone - 2 * Look.space.md
            height: screen.height - 2 * Look.space.md
            radius: Look.radiusNormal
            color: Theme.surface
            border.width: 1
            border.color: Theme.outlineVariant
        }

        BarContent {
            // The weather node's item (indicator@1's fake).
            indicatorFake: "weather"
            visible: c.bar !== ""
            x: c.bar === "right" ? parent.width - width - Look.barMargin : Look.barMargin
            y: Look.barMargin
            width: Look.barWidth
            height: parent.height - 2 * Look.barMargin
            cfg: Object.assign({}, BarConfig.builtinDefault, {
                position: c.bar === "" ? "left" : c.bar,
                corners: c.corners,
                entries: ["workspaces", "spacer", "weather", "clock", "audio", "modes"]
            })
            monitorName: "DP-1"
            indicators: Items.indicators(true, 0.54, false, [
                {
                    id: 1,
                    kind: "speaker",
                    label: "Speakers",
                    active: true
                }
            ], null)
            workspaceSlots: Fake.workspaceSlots
            workspaceSpecial: ""
            dockJoin: c.merged ? dock.join : ""
        }

        // Corners "all": the two screen corners away from the bar.
        Repeater {
            model: c.bar !== "" && c.corners === "all" && !Look.barFloating ? [true, false] : []

            ScreenCornerShape {
                required property bool modelData
                atTop: modelData
                atRight: c.bar === "left"
                x: atRight ? parent.width - width : 0
                y: atTop ? 0 : parent.height - height
            }
        }

        WidgetDockBody {
            id: dock
            readonly property real offset: c.merged ? c.barReserve - lead : 0
            x: c.edge === "left" ? offset : parent.width - offset - width
            width: implicitWidth
            height: parent.height
            edge: c.edge
            sections: c.sections
            merged: c.merged
            inset: c.merged && !Look.barFloating ? Look.dockOverlap : 0
            fillets: !c.merged || c.corners !== "square"
            separate: c.separate
            shown: c.shown
            calendarView: c.calendarView
            screenName: "DP-1"
            mediaPlayer: c.player
            mediaPlayers: c.players
        }
    }
}
