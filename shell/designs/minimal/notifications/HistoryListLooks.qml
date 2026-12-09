pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../../../modules/notifications/historyRows.js" as Rows
import "../blocks"

// The timeline and filters looks of the history (HistoryPanelContent picks
// them): timeline (compact rows under Today / Yesterday / Older, a search
// field on top), filters (a chip per app, critical entries pinned on top).
// A critical entry is the critical popup card in both; its close button
// deletes it.
// Keys (both): Up/Down pick, Enter runs the default action (the entry leaves
// history, the panel closes), Delete removes, Shift+Delete clears, Esc
// closes. Timeline: typing goes to the search; Esc clears a search first.
// Filters: Left/Right switch the filter.
//   history:  protocol `history` entries (default: live)
//   serving:  the notification server runs (default: live)
//   look:     "timeline" | "filters" (default: live)
//   dnd:      do not disturb is on (default: live)
//   framed:   its own floating surface (place = "float"); false inside the
//             drawer, which draws the surface
//   query:    the search text (timeline)
//   filter:   the app filter ("" = all; an app no longer listed = all)
//   shown:    the panel is shown: resets the clock, the search and the
//             selection and focuses the list when it turns true; the
//             times tick only while true
Item {
    id: panel

    property var history: Notifications.history
    property bool serving: Notifications.serving
    property string look: Notifications.look
    property bool dnd: Notifications.dnd
    property bool framed: true
    property alias query: search.text
    property string filter: ""
    property bool shown: false

    // Wall clock for the times; ticks only while the panel is shown.
    property real now: Date.now()

    // Local midnight; changes once a day, so the rows are not rebuilt on
    // every tick.
    readonly property real _dayStart: {
        const d = new Date(now);
        return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
    }
    readonly property var _apps: Rows.apps(history)
    readonly property string _filter: _apps.some(a => a.app === filter) ? filter : ""
    readonly property var rows: look === "timeline" ? Rows.timeline(history, query, _dayStart) : Rows.filters(history, _filter)

    // The picked row's key; kept across history refreshes (the row next to
    // it when it is gone).
    property string selectedKey: ""
    property int _selIndex: 0

    function _shownFn() {
        return () => true;
    }

    function select(i: int): void {
        if (i < 0 || i >= rows.length) {
            selectedKey = "";
            return;
        }
        selectedKey = rows[i].key;
        _selIndex = i;
        list.positionViewAtIndex(i, ListView.Contain);
    }

    function _reselect(): void {
        select(Rows.find(rows, selectedKey, _selIndex, _shownFn()));
    }

    onRowsChanged: Qt.callLater(_reselect)

    onShownChanged: {
        if (shown) {
            now = Date.now();
            query = "";
            selectedKey = "";
            _selIndex = 0;
            Qt.callLater(_reselect);
            list.forceActiveFocus();
        }
    }

    // A closed reply field leaves the keys to the list again.
    Connections {
        target: Notifications
        function onReplyEnded() {
            if (panel.shown)
                list.forceActiveFocus();
        }
    }

    Timer {
        interval: 30000
        repeat: true
        running: panel.shown
        onTriggered: panel.now = Date.now()
    }

    function _cycleFilter(dir: int): void {
        const options = [""].concat(_apps.map(a => a.app));
        const i = options.indexOf(_filter);
        filter = options[(i + dir + options.length) % options.length];
    }

    // The shared keys; true if the key was used.
    function handleKey(event): bool {
        const i = rows.findIndex(r => r.key === selectedKey);
        const row = i >= 0 ? rows[i] : undefined;
        const n = row?.n;
        const k = event.key;
        if (k === Qt.Key_Escape) {
            if (look === "timeline" && query !== "")
                query = "";
            else
                Notifications.close();
        } else if (k === Qt.Key_Up) {
            select(Rows.step(rows, i, -1, _shownFn()));
        } else if (k === Qt.Key_Down) {
            select(Rows.step(rows, i, 1, _shownFn()));
        } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (n && Notifications.canOpen(n)) {
                Notifications.activate(n.id);
                Notifications.close();
            }
        } else if (k === Qt.Key_Delete) {
            if (event.modifiers & Qt.ShiftModifier)
                Notifications.clear();
            else if (n)
                Notifications.remove(n.id);
        } else if (look === "filters" && (k === Qt.Key_Left || k === Qt.Key_Right)) {
            _cycleFilter(k === Qt.Key_Left ? -1 : 1);
        } else {
            return false;
        }
        return true;
    }

    // Timeline: a typed character starts (or continues) the search.
    function _typed(event): bool {
        if (look !== "timeline" || event.text === "" || event.text.charCodeAt(0) < 32 || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
            return false;
        search.forceActiveFocus();
        query += event.text;
        return true;
    }

    component DndButton: IconButton {
        size: "sm"
        kind: panel.dnd ? "filled" : "tonal"
        // Off: a quiet raised surface, on: primary.
        fill: panel.dnd ? Theme.primary : Look.surfaceColor("high")
        contentColor: panel.dnd ? Theme.onPrimary : Theme.onSurface
        icon: "notifications_paused"
        iconSize: Look.icon.md
        accessibleName: panel.dnd ? "Do not disturb is on" : "Do not disturb"
        activeFocusOnTab: false
        onClicked: Notifications.toggleDnd()
    }

    component ClearButton: IconButton {
        visible: panel.history.length > 0
        size: "sm"
        kind: "tonal"
        icon: "clear_all"
        iconSize: Look.icon.md
        accessibleName: "Clear all"
        activeFocusOnTab: false
        onClicked: Notifications.clear()
    }

    Surface {
        anchors.fill: parent
        anchors.margins: Look.spacing
        visible: panel.framed
        level: "low"
        radius: Look.radiusLarge
        floating: true
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: panel.framed ? Look.spacing + Look.padding : Look.padding
        spacing: Look.spacing

        // Timeline: the search, small do not disturb and clear buttons.
        RowLayout {
            visible: panel.look === "timeline"
            Layout.fillWidth: true
            spacing: Look.space.sm

            Field {
                id: search
                Layout.fillWidth: true
                icon: "search"
                placeholder: "Search notifications"
                onKeyPressed: event => {
                    const k = event.key;
                    if (k === Qt.Key_Up || k === Qt.Key_Down || k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Escape)
                        event.accepted = panel.handleKey(event);
                }
            }
            DndButton {}
            ClearButton {}
        }

        // Filters: a chip per app ("All" first), small do not disturb and
        // clear buttons.
        RowLayout {
            visible: panel.look === "filters"
            Layout.fillWidth: true
            spacing: Look.space.sm

            Flow {
                Layout.fillWidth: true
                spacing: Look.space.xs

                Repeater {
                    model: [
                        {
                            app: "",
                            count: panel.history.length
                        }
                    ].concat(panel._apps)

                    Chip {
                        id: chip
                        required property var modelData
                        required property int index
                        readonly property bool on: modelData.app === panel._filter

                        kind: on ? "accent" : "surface"
                        text: (index === 0 ? "All" : (modelData.app || "Other")) + " " + modelData.count

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.filter = chip.modelData.app
                        }
                    }
                }
            }
            DndButton {
                Layout.alignment: Qt.AlignTop
            }
            ClearButton {
                Layout.alignment: Qt.AlignTop
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Label {
                anchors.centerIn: parent
                visible: list.count === 0
                role: "body"
                color: Theme.onSurfaceVariant
                text: !panel.serving ? "Notification server off" : panel.history.length === 0 ? "No notifications" : "No matches"
            }

            StyledListView {
                id: list

                anchors.fill: parent
                clip: true
                focus: true
                spacing: 0
                boundsBehavior: Flickable.StopAtBounds
                model: panel.rows

                Keys.onPressed: event => {
                    if (panel.handleKey(event) || panel._typed(event))
                        event.accepted = true;
                }

                // One row: its gap below is part of its height.
                delegate: Item {
                    id: d
                    required property var modelData
                    required property int index
                    readonly property var row: modelData
                    readonly property bool _selected: panel.selectedKey === row.key
                    // Timeline rows sit closer than filter cards.
                    readonly property real _gap: row.kind === "section" ? 0 : panel.look === "filters" ? Look.spacing : Look.space.sm

                    width: ListView.view.width
                    height: loader.implicitHeight + _gap

                    Loader {
                        id: loader
                        width: d.width
                        sourceComponent: d.row.kind === "critical" ? criticalItem : d.row.kind === "section" ? sectionItem : rowItem
                    }

                    Component {
                        id: rowItem

                        HistoryRow {
                            notification: d.row.n
                            variant: panel.look === "filters" ? "card" : "row"
                            now: panel.now
                            selected: d._selected
                            onClicked: panel.select(d.index)
                        }
                    }

                    Component {
                        id: criticalItem

                        NotificationCard {
                            notification: d.row.n
                            now: panel.now
                            closable: true
                            pinned: d.row.pinned === true
                            floating: false
                            compact: true
                            bodyLines: 3
                            selected: d._selected
                            onClicked: panel.select(d.index)
                            onCloseClicked: Notifications.remove(d.row.n.id)
                            onActionClicked: key => {
                                Notifications.invoke(d.row.n.id, key);
                                Notifications.close();
                            }
                        }
                    }

                    Component {
                        id: sectionItem

                        Item {
                            implicitHeight: title.implicitHeight + (d.index > 0 ? Look.space.sm : 0) + Look.space.xs

                            Label {
                                id: title
                                x: Look.space.sm
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: Look.space.xs
                                role: "caption"
                                color: Theme.outline
                                font.letterSpacing: 0.5
                                font.capitalization: Font.AllUppercase
                                text: d.row.title
                            }
                        }
                    }
                }
            }
        }
    }
}
