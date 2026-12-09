import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/fingerprint"
import "../../../modules/fingerprint/names.js" as Names
import ".."
import "../blocks"

// The fingerprint window's content (171, FE1 + FH1): a header, the page
// the daemon's state picks (Fingerprint.page: the list, the scan, or why
// it can't enroll), the status line; the "Add a finger" menu and the
// remove confirm over it. Keyboard first: ↑/↓ rows, Del removes, A or
// Enter adds, Esc leaves the page (the list: closes).
//   menuOpen, confirming ("" none, a finger, or "all"): what is over the page
//   closeRequested()
FocusScope {
    id: root

    property bool menuOpen: false
    property string confirming: ""
    property bool moreOpen: false

    signal closeRequested

    readonly property string page: Fingerprint.page

    function openMenu(): void {
        moreOpen = false;
        menuOpen = true;
        menu.current = menu.firstFree(0, 1);
    }
    function picked(finger: string): void {
        menuOpen = false;
        Fingerprint.add(finger);
    }
    function back(): void {
        if (confirming !== "")
            confirming = "";
        else if (menuOpen || moreOpen) {
            menuOpen = false;
            moreOpen = false;
        } else if (page === "scan")
            Fingerprint.stop();
        else if (page === "permission")
            Fingerprint.back();
        else
            closeRequested();
    }
    function confirm(): void {
        const f = confirming;
        confirming = "";
        if (f === "all")
            Fingerprint.removeAll();
        else if (f !== "")
            Fingerprint.remove(f);
    }

    focus: true
    Keys.onPressed: e => {
        const k = e.key;
        e.accepted = true;
        if (k === Qt.Key_Escape)
            back();
        else if (confirming !== "") {
            if (k === Qt.Key_Return || k === Qt.Key_Enter)
                confirm();
        } else if (menuOpen) {
            if (k === Qt.Key_Down)
                menu.move(1);
            else if (k === Qt.Key_Up)
                menu.move(-1);
            else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                menu.pick();
        } else if (page === "list") {
            const n = Fingerprint.fingers.length;
            if (k === Qt.Key_Down && n > 0)
                list.current = Math.min(n - 1, list.current + 1);
            else if (k === Qt.Key_Up && n > 0)
                list.current = Math.max(0, list.current - 1);
            else if (k === Qt.Key_Delete && list.current >= 0 && list.current < n)
                confirming = Fingerprint.fingers[list.current].finger;
            else if (k === Qt.Key_A || k === Qt.Key_Return || k === Qt.Key_Enter)
                openMenu();
            else
                e.accepted = false;
        } else if (page === "scan" && Fingerprint.enroll?.done) {
            if (k === Qt.Key_Return || k === Qt.Key_Enter)
                Fingerprint.stop();
            else if (k === Qt.Key_A)
                openMenu();
        } else if (page === "scan" && (k === Qt.Key_Return || k === Qt.Key_Enter)) {
            if (Fingerprint.error === "failed")
                Fingerprint.retry();
            else if (Fingerprint.error === "duplicate")
                openMenu();
        } else if (page === "permission" && (k === Qt.Key_Return || k === Qt.Key_Enter))
            Fingerprint.retry();
        else
            e.accepted = false;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Header: back on a sub-page, the title, ⋮ (remove all).
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: FingerprintLook.header
            Layout.leftMargin: root.sub ? Look.space.sm : Look.space.lg
            Layout.rightMargin: Look.space.sm
            spacing: Look.space.sm

            IconButton {
                visible: root.sub
                icon: "arrow_back"
                kind: "plain"
                size: "sm"
                accessibleName: "Back"
                onClicked: root.back()
            }
            Label {
                Layout.fillWidth: true
                role: "title"
                text: root.sub ? "Add a finger" : "Fingerprints"
            }
            IconButton {
                visible: root.page === "list" && Fingerprint.fingers.length > 0
                icon: "more_vert"
                kind: "plain"
                size: "sm"
                accessibleName: "More"
                onClicked: root.moreOpen = !root.moreOpen
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: Look.space.lg
            Layout.rightMargin: Look.space.lg
            Layout.bottomMargin: Look.space.lg

            FingerprintList {
                id: list
                anchors.fill: parent
                visible: root.page === "list"
                onRemove: f => root.confirming = f
                onAdd: root.openMenu()
            }
            FingerprintScan {
                anchors.fill: parent
                visible: root.page === "scan"
                onCancel: Fingerprint.page === "scan" && Fingerprint.error !== "" ? Fingerprint.back() : Fingerprint.stop()
                onDone: Fingerprint.stop()
                onAnother: root.openMenu()
            }
            FingerprintNotice {
                anchors.fill: parent
                visible: root.page === "none"
                icon: "sensors_off"
                title: Fingerprint.reader === "no-fprintd" ? "fprintd isn't running" : "No fingerprint reader"
                text: Fingerprint.reader === "no-fprintd" ? "Spectra adds fingers through fprintd, and it is not on the system bus." : "fprintd is running but sees no reader. Plug one in, or check that your reader is supported by libfprint."
                tip: "On NixOS: <tt>services.fprintd.enable = true;</tt> Some readers need <tt>services.fprintd.tod</tt> with a driver."
            }
            FingerprintNotice {
                anchors.fill: parent
                visible: root.page === "busy"
                icon: "hourglass_top"
                title: "The reader is busy"
                text: "Another program is using it (an open fprintd-enroll, a login prompt). Spectra tries again when it's free."
            }
            ColumnLayout {
                anchors.fill: parent
                visible: root.page === "permission"
                spacing: Look.space.md

                FingerprintNotice {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    icon: "admin_panel_settings"
                    title: "Permission needed"
                    text: "Adding a finger asks polkit (net.reactivated.fprint.device.enroll). Your system wants a password for it, and no polkit agent answered."
                    tip: "Run a polkit agent, or allow it for your own user without a prompt: a polkit rule for <tt>net.reactivated.fprint.device.enroll</tt> when <tt>subject.local &amp;&amp; subject.active</tt>."
                }
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: Look.space.sm

                    Button {
                        kind: "tonal"
                        text: "Back"
                        onClicked: Fingerprint.back()
                    }
                    Button {
                        text: "Try again"
                        onClicked: Fingerprint.retry()
                    }
                }
            }
        }
        FingerprintStatus {
            Layout.fillWidth: true
            page: root.page
        }
    }

    readonly property bool sub: page === "scan" || page === "permission"

    // ⋮: remove every finger.
    Surface {
        visible: root.moreOpen && root.page === "list"
        anchors.right: parent.right
        anchors.rightMargin: Look.space.sm
        y: FingerprintLook.header
        width: FingerprintLook.menu
        implicitHeight: removeAll.implicitHeight + 2 * Look.space.sm
        level: "highest"
        radius: Look.radiusNormal
        floating: true

        ListRow {
            id: removeAll
            anchors.fill: parent
            anchors.margins: Look.space.sm
            implicitHeight: Look.control.sm
            radius: Look.radiusFull
            Accessible.name: "Remove all fingers"
            onClicked: {
                root.moreOpen = false;
                root.confirming = "all";
            }

            Label {
                anchors.verticalCenter: parent.verticalCenter
                x: Look.space.md
                color: Theme.error
                text: "Remove all fingers"
            }
        }
    }
    FingerprintMenu {
        id: menu
        visible: root.menuOpen
        x: Math.round((root.width - width) / 2)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: FingerprintLook.status + Look.space.lg + Look.control.md + Look.space.sm
        onPicked: f => root.picked(f)
        onDismissed: root.menuOpen = false
    }
    FingerprintConfirm {
        anchors.fill: parent
        visible: root.confirming !== ""
        title: root.confirming === "all" ? "Remove all fingers?" : "Remove " + Names.finger(root.confirming) + "?"
        text: root.confirming === "all" ? "None of them will unlock the lock or the vault any more. You can add them again." : "It won't unlock the lock or the vault any more. You can add it again."
        onAccepted: root.confirm()
        onCancelled: root.confirming = ""
    }
}
