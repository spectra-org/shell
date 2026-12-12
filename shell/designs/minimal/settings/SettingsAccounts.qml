pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/settings"
import ".."
import "../calendar"
import "../home"
import "../music"
import "../nextcloud"

// Settings › an app's account (178 AE): the app's own accounts page (the
// kit's AccountsPage with the app's provider, which talks to the app's
// service from this process), filling the band. While sharing the page
// goes: every account shows its user and server.
//   app: "nextcloud" | "calendar" | "music" | "home"
Item {
    id: root

    property string app: ""
    readonly property bool fill: true
    readonly property bool hasMain: false

    implicitHeight: 0

    SettingsNotice {
        visible: Settings.sharing
        anchors.fill: parent
        icon: "visibility_off"
        title: "Hidden while sharing"
        text: "Accounts show their users and servers. They come back when the share ends."
    }
    Loader {
        anchors.fill: parent
        active: !Settings.sharing
        sourceComponent: {
            switch (root.app) {
            case "nextcloud":
                return nextcloud;
            case "calendar":
                return calendar;
            case "music":
                return music;
            case "home":
                return home;
            default:
                return null;
            }
        }
    }

    Component {
        id: nextcloud
        NextcloudAccountsPage {}
    }
    Component {
        id: calendar
        CalendarAccountsPage {}
    }
    Component {
        id: music
        MusicAccountsPage {}
    }
    Component {
        id: home
        HomeAccountsPage {}
    }
}
