import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/fingerprint"
import "../../../modules/fingerprint/names.js" as Names
import ".."
import "../blocks"
import "../fingerprint"

// Adding a finger as a page of a PanelFrame (173; the welcome, later the
// settings window), on the Fingerprints window's pieces and the daemon's
// state (Fingerprint): pick a finger on two hands, then FE1's scan (the
// print, the retry hint), done ("Add another") or failed ("Try again"), or
// why it can't (busy, permission). Leaving the page (`active` false)
// stops an enroll, which releases the reader.
//   active: shown
//   hasMain, mainText, mainIcon, mainEnabled, main(); extraText,
//   extraIcon, extra(); back(): bool
Item {
    id: root

    property bool active: true
    // As tall as the frame's band: the print centres in it.
    readonly property bool fill: true
    // Right index first: the one most readers are placed for.
    property int selected: Names.firstFree(Fingerprint.added, 6, 1)

    readonly property string error: Fingerprint.error
    readonly property bool finished: Fingerprint.enroll?.done === true
    readonly property string view: Fingerprint.page === "scan" || Fingerprint.page === "busy" || Fingerprint.page === "permission" ? Fingerprint.page : "pick"
    readonly property bool ended: error === "failed" || error === "disconnected"

    readonly property bool hasMain: !finished
    readonly property string mainText: {
        if (view === "pick")
            return "Start";
        if (view === "permission" || ended)
            return "Try again";
        if (error === "duplicate")
            return "Another finger";
        return view === "busy" ? "Waiting…" : "Touch the reader…";
    }
    readonly property string mainIcon: view === "pick" ? "fingerprint" : view === "permission" || ended ? "refresh" : ""
    readonly property bool mainEnabled: view === "pick" ? selected >= 0 && Names.free(Fingerprint.added, selected) : view === "permission" || ended || error === "duplicate"
    function main(): void {
        if (view === "pick")
            Fingerprint.add(Names.FINGERS[selected]);
        else if (view === "permission" || ended)
            Fingerprint.retry();
        else if (error === "duplicate")
            again();
    }
    readonly property string extraText: finished ? "Add another" : ""
    readonly property string extraIcon: "add"
    function extra(): void {
        again();
    }
    // Back leaves the scan (the enroll stops) before it leaves the page.
    function back(): bool {
        if (view === "pick")
            return false;
        if (view === "scan" && error === "")
            Fingerprint.stop();
        else
            Fingerprint.back();
        return true;
    }
    function again(): void {
        if (error !== "")
            Fingerprint.back();
        else
            Fingerprint.stop();
        selected = Names.firstFree(Fingerprint.added, Math.max(0, selected), 1);
    }

    implicitHeight: view === "pick" ? pick.implicitHeight : scan.implicitHeight

    onActiveChanged: if (!active && Fingerprint.enroll !== null)
        Fingerprint.stop()
    Binding {
        target: Fingerprint
        property: "panel"
        value: root.active
    }

    ColumnLayout {
        id: pick
        visible: root.view === "pick"
        width: parent.width
        spacing: Look.space.lg

        FingerPicker {
            Layout.fillWidth: true
            current: root.selected
            onPicked: i => root.selected = i
        }
        Label {
            Layout.fillWidth: true
            role: "bodySmall"
            color: Theme.onSurfaceVariant
            elide: Text.ElideRight
            text: [Fingerprint.info.device ?? "", Fingerprint.fingers.length === 1 ? "1 finger added" : Fingerprint.fingers.length > 1 ? Fingerprint.fingers.length + " fingers added" : ""].filter(s => s !== "").join(" · ")
        }
    }
    FingerprintScan {
        id: scan
        visible: root.view === "scan"
        anchors.fill: parent
        buttons: false
    }
    FingerprintNotice {
        visible: root.view === "busy"
        anchors.fill: parent
        icon: "hourglass_top"
        title: "The reader is busy"
        text: "Another program is using it (an open fprintd-enroll, a login prompt). Spectra tries again when it's free."
    }
    FingerprintNotice {
        visible: root.view === "permission"
        anchors.fill: parent
        icon: "admin_panel_settings"
        title: "Permission needed"
        text: "Adding a finger asks polkit (net.reactivated.fprint.device.enroll), and no polkit agent answered."
        tip: "Turn on Spectra's own agent (<tt>[polkit] enable = true</tt>), or allow it for your user with a polkit rule."
    }
}
