import QtQuick
import "../../../core"
import "../../../modules/nextcloud"
import ".."
import "../blocks"

// One folder pair in the Nextcloud popout: a folder glyph in its state's
// colour, the name over a line (local ↔ remote, progress while a run goes
// and the log gave numbers, else "Syncing…"; conflicts, a pause, an error),
// and at the end the last good sync, the state's glyph or "Open" for a
// conflict (a click opens it).
//   folder: the service's folder ({name, local, remote, state, paused,
//           last_sync, error, progress, pending, conflicts})
//   now:    Unix seconds (default: when built)
//   opened(): a conflict row was clicked
//   manage(): a failed row's Open was pressed (its Try again syncs it)
// A failed row says why in one line (the service's reason) with Try again
// and Open (the app's window, where Show log and the rest are).
ListRow {
    id: root

    required property var folder
    property real now: Date.now() / 1000

    readonly property string st: folder.paused ? "paused" : (folder.state ?? "idle")
    readonly property int conflicts: (folder.conflicts ?? []).length
    readonly property var progress: folder.progress ?? null
    readonly property bool counted: st === "syncing" && progress !== null && (progress.files_total ?? 0) > 0
    readonly property string pair: (folder.local ?? "") + " ↔ " + (folder.remote ?? "")
    readonly property string line: {
        // Held up by something the user can fix: a warning, not a failure.
        if (st === "syncing" && warned)
            return folder.warning.reason;
        if (st === "syncing")
            return counted ? progress.files_done + " of " + progress.files_total + " files" : progress !== null && progress.files_done > 0 ? NextcloudWords.plural(progress.files_done, "file", "files") + " so far" : "Syncing…";
        if (st === "conflict")
            return pair + " · " + NextcloudWords.plural(conflicts, "conflict", "conflicts");
        if (st === "paused")
            return pair + " · paused";
        if (st === "error")
            return (folder.reason ?? NextcloudWords.error(folder.error ?? "")) + (conflicts > 0 ? " · " + NextcloudWords.plural(conflicts, "conflict", "conflicts") : "");
        if (st === "pending" && (folder.pending ?? 0) > 0)
            return NextcloudWords.plural(folder.pending, "change", "changes") + " waiting";
        return pair;
    }

    readonly property bool failed: st === "error"
    readonly property bool warned: st === "syncing" && (folder.warning?.reason ?? "") !== ""

    signal opened
    // A failed row's Open: the window's Folders page.
    signal manage

    height: Math.max(Look.control.lg, text.implicitHeight + 2 * Look.space.sm)
    radius: Look.radiusSmall
    Accessible.name: (folder.name ?? "") + ", " + line
    onClicked: {
        if (root.st === "conflict")
            root.opened();
    }

    Icon {
        id: icon
        x: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        name: "folder"
        filled: true
        size: Look.icon.md
        color: NextcloudWords.tone(root.st)
    }
    Column {
        id: text
        anchors.left: icon.right
        anchors.leftMargin: Look.space.md
        anchors.right: end.left
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.xs / 2

        Label {
            width: parent.width
            role: "bodyStrong"
            elide: Text.ElideRight
            text: root.folder.name ?? ""
        }
        Label {
            width: parent.width
            role: "bodySmall"
            color: root.failed ? Theme.error : root.warned ? Theme.yellow : Theme.onSurfaceVariant
            elide: Text.ElideRight
            // A reason is a sentence: two lines in the narrow popout.
            wrapMode: root.failed || root.warned ? Text.Wrap : Text.NoWrap
            maximumLineCount: root.failed || root.warned ? 2 : 1
            text: root.line
        }
        Row {
            objectName: "nextcloudFailActions"
            visible: root.failed
            topPadding: Look.space.xs
            spacing: Look.space.sm

            Button {
                kind: "tonal"
                size: "sm"
                icon: "sync"
                text: "Try again"
                Accessible.name: "Try again (" + (root.folder.name ?? "") + ")"
                onClicked: Nextcloud.syncFolder(root.folder.id ?? "")
            }
            Button {
                kind: "tonal"
                size: "sm"
                icon: "open_in_new"
                text: "Open"
                Accessible.name: "Open " + (root.folder.name ?? "") + " in the Nextcloud window"
                onClicked: root.manage()
            }
        }
        Rectangle {
            visible: root.counted
            width: parent.width
            height: Look.space.xs
            radius: height / 2
            color: Theme.surfaceContainerHighest

            Rectangle {
                width: parent.width * Math.min(1, root.counted ? root.progress.files_done / root.progress.files_total : 0)
                height: parent.height
                radius: height / 2
                color: Theme.primary
            }
        }
    }
    Row {
        id: end
        anchors.right: parent.right
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.xs

        Icon {
            visible: name !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: NextcloudWords.folderGlyph(root.st)
            size: Look.icon.sm
            color: NextcloudWords.tone(root.st)
        }
        Label {
            visible: text !== ""
            anchors.verticalCenter: parent.verticalCenter
            role: root.st === "conflict" ? "label" : "caption"
            color: root.st === "conflict" ? Theme.yellow : Theme.onSurfaceVariant
            text: root.st === "conflict" ? "Open" : root.st === "idle" ? NextcloudWords.ago(root.folder.last_sync ?? 0, root.now) : ""
        }
    }
}
