pragma ComponentBehavior: Bound

import QtQuick
import "../../../core"
import "../../../modules/nextcloud"
import ".."
import "../blocks"

// The Nextcloud entry's popout (174 NB1): "Nextcloud" over the account
// (user · server · what happens), one row per folder pair (a conflict row
// opens the folder of the conflict), then Pause all / Resume all, Sync now,
// Manage folders (the app's Folders page) and Open in browser. Sign-in needed: a banner and "Sign in" (the app's
// window; the browser opens only from there, on the user's press). During
// a share (privacy.nextcloud) no folder names, user or server: "3 folders".
//   popouts: the bar's BarPopoutState (closed after an action)
Column {
    id: root

    property var popouts: null

    readonly property var account: Nextcloud.account
    readonly property var folders: Nextcloud.folders
    readonly property string kind: Nextcloud.kind
    readonly property bool hide: Nextcloud.hideNames
    readonly property bool signin: kind === "signin"
    readonly property real now: Date.now() / 1000
    readonly property var busy: folders.find(f => !f.paused && f.state === "syncing") ?? null

    readonly property string status: {
        if (signin)
            return "not signed in";
        if (kind === "syncing")
            return busy !== null && !hide ? "syncing " + busy.name : "syncing";
        if (kind === "conflict")
            return NextcloudWords.plural(Nextcloud.conflicts, "conflict", "conflicts");
        if (kind === "error")
            return "a folder failed" + (Nextcloud.conflicts > 0 ? " · " + NextcloudWords.plural(Nextcloud.conflicts, "conflict", "conflicts") : "");
        if (kind === "paused")
            return "paused";
        const ago = NextcloudWords.ago(Nextcloud.lastSync, now);
        return ago !== "" ? "all synced " + ago : "all synced";
    }

    // BarPopoutBody fits the popout to this.
    readonly property real naturalWidth: Look.barAudioMenuWidth

    width: naturalWidth
    spacing: Look.space.md

    function done(): void {
        if (root.popouts !== null)
            root.popouts.close();
    }

    Column {
        width: root.width
        spacing: Look.space.xs

        Row {
            height: Look.control.sm
            spacing: Look.space.sm

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "cloud"
                filled: true
                size: Look.icon.md
                color: Theme.primary
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "title"
                text: "Nextcloud"
            }
        }
        Label {
            width: root.width
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            elide: Text.ElideRight
            text: (root.hide || !root.account ? [] : [root.account.user, root.account.host]).concat([root.status]).filter(s => !!s).join(" · ")
        }
    }

    Rectangle {
        visible: root.signin
        width: root.width
        height: banner.implicitHeight + 2 * Look.space.md
        radius: Look.radiusSmall
        color: Theme.errorContainer

        Icon {
            id: key
            x: Look.space.md
            y: Look.space.md
            name: "key"
            filled: true
            size: Look.icon.md
            color: Theme.onErrorContainer
        }
        Label {
            id: banner
            anchors.left: key.right
            anchors.leftMargin: Look.space.sm
            anchors.right: parent.right
            anchors.rightMargin: Look.space.md
            y: Look.space.md
            role: "bodySmall"
            paragraph: true
            wrapMode: Text.Wrap
            color: Theme.onErrorContainer
            text: (root.account?.login === "expired" ? "Sign in again. The server refused the app password." : "Sign in to Nextcloud.") + " Nothing syncs until you sign in; your files stay as they are."
        }
    }

    // During a share: one line for every folder.
    ListRow {
        visible: !root.signin && root.hide && root.folders.length > 0
        width: root.width
        height: Look.control.lg
        radius: Look.radiusSmall
        Accessible.name: hidden.text

        Icon {
            id: hiddenIcon
            x: Look.space.sm
            anchors.verticalCenter: parent.verticalCenter
            name: "folder"
            filled: true
            size: Look.icon.md
            color: NextcloudWords.tone(root.kind)
        }
        Label {
            id: hidden
            anchors.left: hiddenIcon.right
            anchors.leftMargin: Look.space.md
            anchors.verticalCenter: parent.verticalCenter
            role: "bodyStrong"
            text: NextcloudWords.plural(root.folders.length, "folder", "folders")
        }
    }

    Column {
        visible: !root.signin && !root.hide
        width: root.width
        spacing: Look.space.xs / 2

        Repeater {
            model: root.signin || root.hide ? [] : root.folders

            NextcloudFolderRow {
                required property var modelData
                width: root.width
                folder: modelData
                now: root.now
                onOpened: {
                    Nextcloud.openConflict(modelData);
                    root.done();
                }
                onManage: {
                    Nextcloud.manageFolders();
                    root.done();
                }
            }
        }
    }

    Flow {
        width: root.width
        spacing: Look.space.sm

        Button {
            visible: root.signin
            size: "sm"
            icon: "login"
            text: "Sign in"
            onClicked: {
                Nextcloud.signIn();
                root.done();
            }
        }
        Button {
            visible: !root.signin && root.folders.length > 0
            kind: "tonal"
            size: "sm"
            icon: Nextcloud.allPaused ? "play_arrow" : "pause"
            text: Nextcloud.allPaused ? "Resume all" : "Pause all"
            onClicked: Nextcloud.allPaused ? Nextcloud.resumeAll() : Nextcloud.pauseAll()
        }
        Button {
            visible: !root.signin && root.folders.length > 0
            kind: "tonal"
            size: "sm"
            icon: "sync"
            text: "Sync now"
            onClicked: Nextcloud.syncNow()
        }
        Button {
            visible: !root.signin
            kind: "tonal"
            size: "sm"
            icon: "folder_managed"
            text: "Manage folders"
            onClicked: {
                Nextcloud.manageFolders();
                root.done();
            }
        }
        Button {
            visible: !root.signin && (root.account?.url ?? "") !== ""
            kind: "tonal"
            size: "sm"
            icon: "open_in_new"
            text: "Open in browser"
            onClicked: {
                Nextcloud.openInBrowser();
                root.done();
            }
        }
    }
}
