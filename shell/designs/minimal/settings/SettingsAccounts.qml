pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/settings"
import ".."
import "../blocks"
import "../accounts"
import "accounts"

// Settings › an app's accounts (178 AC2 + AS1): the app's accounts as
// compact cards (from the app's own provider, AppAccounts), a shared
// account it only uses as a reference row to the owner's page, the app's
// switches. The window's band adds an account (Add account, Sync all); the
// add and sign-in steps are the app's own, in the window's sheet. While
// sharing, names and servers hide (states and actions stay) and the steps
// don't open (they show the server and the user).
//   app: "nextcloud" | "calendar" | "music" | "home"
//   the frame's: hasMain, mainText, …, extraText, extra(); sheet, closeSheet()
Item {
    id: root

    property string app: ""
    // "+" adds one, a name signs it in again, "" no sheet.
    property string adding: ""
    // The card whose ⋮ actions show, the one whose sign-out asks.
    property string more: ""
    property string confirming: ""

    readonly property bool hide: Settings.sharing
    readonly property var cards: AppAccounts.cards(app)
    readonly property var refs: AppAccounts.refs(app)
    readonly property var switches: AppAccounts.switches(app)
    readonly property bool empty: cards.length === 0 && refs.length === 0
    readonly property string appName: AppAccounts.names[app] ?? ""
    readonly property bool fill: empty

    readonly property bool hasMain: AccountActions.canAdd(app)
    readonly property string mainText: AccountActions.addText(app)
    readonly property string mainIcon: app === "nextcloud" ? "login" : "add"
    readonly property bool mainEnabled: !hide && adding === ""
    function main(): void {
        adding = "+";
    }
    readonly property string extraText: AccountActions.canSync(app) ? "Sync all" : ""
    readonly property string extraIcon: "sync"
    function extra(): void {
        AccountActions.syncAll(app);
    }
    readonly property Component sheet: adding !== "" && !hide ? sheetComponent : null
    function closeSheet(): void {
        adding = "";
    }

    onAppChanged: adding = more = confirming = ""
    onHideChanged: if (hide)
        adding = ""
    implicitHeight: empty ? 0 : column.implicitHeight

    component Heading: Row {
        property alias text: label.text
        width: parent.width
        spacing: Look.space.sm

        Label {
            id: label
            role: "caption"
            color: Theme.outline
            font.letterSpacing: 0.5
            font.capitalization: Font.AllUppercase
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - label.width - Look.space.sm
            height: Look.stroke.hairline
            color: Theme.outlineVariant
        }
    }

    SettingsNotice {
        visible: root.empty
        anchors.fill: parent
        icon: "person_add"
        title: "No " + root.appName + " account yet"
        text: root.app === "nextcloud" ? "Sign in below; your other apps may use the account too." : "Add one below; its password goes to your keyring."
    }

    Column {
        id: column
        visible: !root.empty
        width: parent.width
        spacing: Look.space.md

        Rectangle {
            visible: root.hide
            width: parent.width
            height: Look.control.md
            radius: Look.radiusSmall
            color: Look.surfaceColor("low")

            Row {
                x: Look.space.md
                anchors.verticalCenter: parent.verticalCenter
                spacing: Look.space.sm

                Icon {
                    name: "visibility_off"
                    size: Look.icon.sm
                    color: Theme.yellow
                }
                Label {
                    role: "caption"
                    color: Theme.onSurfaceVariant
                    text: "Sharing: account names and servers are hidden. States and actions stay."
                }
            }
        }

        Heading {
            visible: root.refs.length > 0
            text: "Shared sign-in"
        }
        Repeater {
            model: root.refs

            AccountRefRow {
                required property var modelData
                width: column.width
                ref: modelData
                openShown: Settings.rows.some(r => r.id === modelData.owner)
                onOpen: Settings.goTo(modelData.owner)
                onToggled: AccountActions.toggleRef(modelData)
            }
        }
        Heading {
            visible: root.refs.length > 0 && root.cards.length > 0
            text: "This app's accounts"
        }
        Repeater {
            model: root.cards

            AccountCard {
                required property var modelData
                width: column.width
                card: modelData
                more: root.more === modelData.name
                confirming: root.confirming === modelData.name
                onFix: root.adding = root.hide ? "" : modelData.name
                onToggleMore: root.more = root.more === modelData.name ? "" : modelData.name
                onSwitched: (id, on) => AccountActions.setSwitch(root.app, modelData.name, id, on)
                onCancelled: root.confirming = ""
                onConfirmed: {
                    root.confirming = root.more = "";
                    AccountActions.act(root.app, modelData.name, "signout");
                }
                onAct: id => {
                    if (id === "signin")
                        root.adding = root.hide ? "" : modelData.name;
                    else if (id === "signout" && root.app === "nextcloud")
                        root.confirming = modelData.name;
                    else
                        AccountActions.act(root.app, modelData.name, id);
                }
            }
        }

        Heading {
            visible: root.switches.length > 0
            text: root.app === "nextcloud" ? "Folder sync" : "For all " + root.appName + " accounts"
        }
        Surface {
            visible: root.switches.length > 0
            width: parent.width
            height: switchCol.implicitHeight + 2 * Look.space.xs
            level: "high"
            radius: Look.radiusNormal

            Column {
                id: switchCol
                x: Look.space.md
                y: Look.space.xs
                width: parent.width - 2 * Look.space.md

                Repeater {
                    model: root.switches

                    AccountSwitch {
                        required property var modelData
                        width: switchCol.width
                        text: modelData.text
                        hint: modelData.hint
                        checked: modelData.checked
                        onToggled: AccountActions.setSwitch(root.app, "", modelData.id, !checked)
                    }
                }
            }
        }
    }

    Component {
        id: sheetComponent
        AccountAddSheet {
            app: root.app
            again: root.adding === "+" ? "" : root.adding
            onDone: root.adding = ""
        }
    }
}
