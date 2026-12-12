import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"
import "../radios"
import "../welcome"

// Settings › About (178): the daemon's version, the config file it read
// and where that comes from (state.settings.about), the look's config
// rows (and a search hit's; SettingsConfigRows), then the welcome's
// checks (WelcomeChecks; run again when the page shows and on Check
// again). Read-only: nothing here changes the config or the system.
//   active: shown (the checks run when it becomes true)
//   the frame's: hasMain, mainText, mainIcon, mainEnabled, main();
//   extraText, extraIcon, extra()
Column {
    id: root

    property bool active: true
    readonly property var about: Daemon.state?.settings?.about ?? null

    readonly property bool hasMain: true
    readonly property string mainText: "Check again"
    readonly property string mainIcon: "refresh"
    readonly property bool mainEnabled: Daemon.live && Welcome.info.checking !== true
    function main(): void {
        Welcome.recheck();
    }
    readonly property string extraText: "Open the welcome"
    readonly property string extraIcon: "waving_hand"
    function extra(): void {
        Welcome.show();
    }

    function source(s: string): string {
        return ({
                nix: "from your Nix config (home-manager)",
                file: "a file of your own",
                none: "not there: every default applies"
            })[s] ?? "";
    }

    spacing: Look.space.md

    onActiveChanged: if (active)
        Welcome.recheck()
    Component.onCompleted: if (active)
        Welcome.recheck()

    WelcomeRow {
        width: parent.width
        icon: "deployed_code"
        title: root.about?.version ? "Spectra " + root.about.version : "Spectra"
        sub: root.about?.version ? "The daemon's version; the apps keep their own" : "The daemon isn't answering"
    }
    WelcomeRow {
        width: parent.width
        icon: "description"
        title: root.about?.config || "No config file"
        sub: root.source(root.about?.source ?? "")

        IconButton {
            visible: (root.about?.config ?? "") !== ""
            kind: "plain"
            size: "sm"
            icon: "content_copy"
            accessibleName: "Copy the config path"
            onClicked: Welcome.copy(root.about.config)
        }
    }
    SettingsConfigRows {
        width: parent.width
        page: "about"
        title: "The active config"
    }
    SectionLabel {
        width: parent.width
        text: "Checks"
    }
    WelcomeChecks {
        width: parent.width
    }
}
