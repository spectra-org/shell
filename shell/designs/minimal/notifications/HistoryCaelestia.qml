pragma ComponentBehavior: Bound

import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../../../modules/notifications/cards.js" as Cards
import "../blocks"

// The caelestia look of the history (a HistoryLook; Caelestia's notification sidebar in
// Spectra's tokens): a quiet title ("17 notifications"; a
// "Popups paused" chip while do not disturb is on), one dark well holding
// one HistoryGroup per app (groups with a critical entry first, then newest
// first), a floating round clear-all button in its corner, and the do not
// disturb switch row under it. Mouse first: a click opens a
// line, the pill or a right click opens a group, a sideways drag or a
// middle click dismisses a line. Empty: a big inbox glyph, "All up to date!".
//   shown:    the panel is shown: closes groups and lines, scrolls to the top
//   open:     {group key: true} groups showing every line
//   few:      lines a closed group shows
HistoryLook {
    id: panel

    property var open: ({})
    property int few: 3

    readonly property var _groups: Cards.groups(history, n => Notifications.splits(n))

    frameLevel: "normal"

    onShowing: {
        open = {};
        flick.contentY = 0;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: panel.framed ? Look.spacing + Look.padding : Look.padding
        spacing: Look.spacing

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: Look.icon.lg
            Layout.leftMargin: Look.space.xs
            Layout.rightMargin: Look.space.xs
            spacing: Look.space.sm

            Label {
                Layout.fillWidth: true
                role: "bodyStrong"
                color: Theme.outline
                textFormat: Text.StyledText
                text: !panel.serving ? "Notification server off" : panel.history.length > 0 ? "<b>" + panel.history.length + "</b> notification" + (panel.history.length === 1 ? "" : "s") : "Notifications"
            }
            Rectangle {
                visible: panel.dnd
                implicitWidth: chip.implicitWidth + 2 * Look.space.sm + Look.space.xs
                implicitHeight: Look.icon.lg
                radius: Look.radiusFull
                color: Theme.yellow

                Row {
                    id: chip
                    anchors.centerIn: parent
                    spacing: Look.space.xs

                    Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        name: "do_not_disturb_on"
                        filled: true
                        size: Look.icon.sm
                        color: Theme.onPrimary
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "label"
                        color: Theme.onPrimary
                        text: "Popups paused"
                    }
                }
            }
        }

        Surface {
            Layout.fillWidth: true
            Layout.fillHeight: true
            level: "low"
            radius: Look.radiusLarge

            Column {
                anchors.centerIn: parent
                visible: panel.history.length === 0
                spacing: Look.space.lg

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: !panel.serving ? "cloud_off" : "inbox"
                    size: HistorySizes.bigGlyph
                    weight: 200
                    color: Look.surfaceColor("high")
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    role: "headline"
                    color: Theme.outlineVariant
                    text: panel.serving ? "All up to date!" : "Notification server off"
                }
            }

            StyledFlickable {
                id: flick
                anchors.fill: parent
                anchors.margins: HistorySizes.wellInset
                visible: panel.history.length > 0
                clip: true
                contentWidth: width
                // Room under the last group for the clear-all button.
                contentHeight: col.implicitHeight + HistorySizes.fab
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height

                ColumnLayout {
                    id: col
                    width: flick.width
                    spacing: HistorySizes.wellInset

                    Repeater {
                        model: panel._groups

                        HistoryGroup {
                            required property var modelData
                            Layout.fillWidth: true
                            group: modelData
                            open: panel.open[modelData.key] === true
                            few: panel.few
                            openedId: panel.openedId
                            now: panel.now
                            onToggled: panel.open = Cards.set(panel.open, modelData.key, !open)
                            onLineToggled: id => panel.openedId = panel.openedId === id ? -1 : id
                        }
                    }
                }
            }

            // Clear all: the floating round button.
            Surface {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: Look.space.lg
                width: HistorySizes.fab
                height: HistorySizes.fab
                visible: panel.history.length > 0
                radius: Look.radiusFull
                color: Theme.primaryContainer
                floating: true

                IconButton {
                    anchors.fill: parent
                    kind: "tonal"
                    fill: "transparent"
                    contentColor: Theme.onPrimaryContainer
                    icon: "clear_all"
                    iconSize: Look.icon.lg
                    accessibleName: "Clear all"
                    activeFocusOnTab: false
                    onClicked: Notifications.clear()
                }
            }
        }

        HistoryDndRow {
            Layout.fillWidth: true
            dnd: panel.dnd
        }
    }
}
