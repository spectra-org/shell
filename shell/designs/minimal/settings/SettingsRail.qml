import QtQuick
import "../../../core"
import "../../../modules/settings"
import ".."
import "../blocks"
import "../panels"

// The settings rail (178 SE2 + SE1's field): the search field on top, the
// pages grouped (Connections, Security, Accounts, then About), the current
// one tinted. The field filters the rows by name; Enter opens the first
// match, Esc clears it. Ctrl+F focuses it (the view).
PanelRail {
    id: rail

    readonly property alias field: search

    icon: "settings"
    title: "Settings"
    rows: Settings.rows.map(r => Object.assign({
            mark: r.id === Settings.page ? "current" : ""
        }, r))
    onPicked: id => Settings.goTo(id)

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
            onAccepted: if (Settings.rows.length > 0)
                Settings.goTo(Settings.rows[0].id)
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
            visible: Settings.rows.length === 0
            role: "body"
            color: Theme.outline
            wrapMode: Text.Wrap
            text: "No page matches."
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
