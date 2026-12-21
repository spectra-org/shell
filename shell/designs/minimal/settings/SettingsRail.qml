import QtQuick
import "../../../core"
import "../../../modules/settings"
import "../../../modules/plugins"
import ".."
import "../blocks"
import "../panels"
import "accounts"

// The settings rail (178 SE2 + SE1's field): the search field on top, the
// pages grouped (Connections, Security, Accounts), the current one tinted,
// each account page with its state dot (AppAccounts).
// Typing replaces the rows with the search's results (pages, items, config
// options; a config hit opens its page with the row tinted, or, when no page
// shows it, its read-only row in place under the hit); Enter
// opens the first, Esc clears it. Ctrl+F focuses it (the view).
PanelRail {
    id: rail

    readonly property alias field: search

    icon: "settings"
    title: "Settings"
    readonly property bool searching: Settings.query.trim() !== ""

    rows: searching ? Settings.results.map(r => Object.assign({
            mark: r.id !== "" && r.id === Settings.picked ? "current" : "",
            open: r.id !== "" && r.id === Settings.expanded
        }, r)) : Settings.rows.map(r => Object.assign({
            mark: r.id === Settings.page ? "current" : "",
            dot: r.group === "Accounts" ? AppAccounts.dot(r.id) : r.id === "plugins" && Plugins.failing ? "error" : ""
        }, r))
    onPicked: id => Settings.pick(id)
    detail: Component {
        SettingsOptionCard {
            row: parent?.row?.option ? Settings.optionRow(parent.row.option) : null
        }
    }

    topContent: [
        Field {
            id: search
            width: parent.width
            height: Look.control.md
            icon: "search"
            placeholder: "Search settings"
            hint: focused || text !== "" ? "" : "Ctrl F"
            fill: Look.surfaceColor("normal")
            text: Settings.query
            onTextChanged: if (Settings.query !== text)
                Settings.query = text
            onAccepted: {
                const first = Settings.results.find(r => r.id !== "");
                if (first)
                    Settings.pick(first.id);
            }
            onKeyPressed: event => {
                if (event.key === Qt.Key_Escape && text !== "") {
                    Settings.query = "";
                    event.accepted = true;
                }
            }
        },
        Label {
            width: parent.width
            topPadding: Look.space.md
            leftPadding: Look.space.md
            visible: rail.searching && Settings.results.length === 0
            role: "body"
            color: Theme.outline
            wrapMode: Text.Wrap
            text: "Nothing matches."
        }
    ]
    Label {
        width: parent.width
        role: "caption"
        color: Theme.outline
        wrapMode: Text.Wrap
        text: "Changes here go to NetworkManager, BlueZ, fprintd and the apps, never to your config."
    }
}
