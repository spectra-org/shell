import QtQuick
import ".."
import "../../../modules/notifications"

// The history panel's inside: picks the look. Mouse first: "stacks" (default):
// HistoryStacks; "caelestia": HistoryCaelestia; "cards": HistoryCards. Keyboard
// driven: "timeline"
//  "filters": HistoryListLooks. HistoryPanel is the window
// around it.
//   history, serving, look, dnd: default live
//   framed:  its own floating surface (place = "float")
//   shown:   the panel is shown (resets and focuses when it turns true)
//   few:     entries a card or group shows before "show more" (cards, caelestia)
//   query, filter: the timeline/filters looks' state (see there)
Item {
    id: panel

    property var history: Notifications.history
    property bool serving: Notifications.serving
    property string look: Notifications.look
    property bool dnd: Notifications.dnd
    property bool framed: true
    property bool shown: false
    property int few: 3
    property string query: ""
    property string filter: ""

    Loader {
        anchors.fill: parent
        focus: true
        sourceComponent: ({
                stacks: stacks,
                caelestia: caelestia,
                cards: cards
            })[panel.look] ?? lists
    }

    Component {
        id: stacks

        HistoryStacks {
            history: panel.history
            serving: panel.serving
            dnd: panel.dnd
            framed: panel.framed
            shown: panel.shown
        }
    }

    Component {
        id: caelestia

        HistoryCaelestia {
            history: panel.history
            serving: panel.serving
            dnd: panel.dnd
            framed: panel.framed
            shown: panel.shown
            few: panel.few
        }
    }

    Component {
        id: cards

        HistoryCards {
            history: panel.history
            serving: panel.serving
            dnd: panel.dnd
            framed: panel.framed
            shown: panel.shown
            few: panel.few
        }
    }

    Component {
        id: lists

        HistoryListLooks {
            history: panel.history
            serving: panel.serving
            look: panel.look
            dnd: panel.dnd
            framed: panel.framed
            shown: panel.shown
            query: panel.query
            filter: panel.filter
        }
    }
}
