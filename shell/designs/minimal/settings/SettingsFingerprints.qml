import QtQuick
import "../../../core"
import "../../../modules/fingerprint"
import "../../../modules/fingerprint/names.js" as Names
import ".."
import "../blocks"
import "../fingerprint"
import "../panels"

// Settings › Fingerprints (178): FH1's list with a remove confirm; "Add a
// finger" (the frame's main button) turns the band into FingerprintPanel
// (the picker, FE1's print, why it can't), as the welcome's step. A scan
// the CLI started (`spectra fingerprint enroll <finger>`) shows the panel
// too. Cancel stops an enroll and goes back to the list.
//   active: shown; adding, confirming ("" none, a finger, "all"): the
//   page's own state (gallery)
//   the frame's: hasMain, mainText, mainIcon, mainEnabled, main();
//   extraText, extraIcon, extra()
Item {
    id: root

    property bool active: true
    property bool adding: false
    property string confirming: ""

    readonly property bool fill: true
    readonly property string view: Fingerprint.page
    readonly property bool none: view === "none"
    readonly property bool panelShown: !none && (adding || view !== "list")
    readonly property var panel: panelShown ? panelLoader.item : null
    readonly property bool finished: Fingerprint.enroll?.done === true

    readonly property bool hasMain: !none
    readonly property string mainText: !panelShown ? "Add a finger" : finished ? "Done" : (panel?.mainText ?? "")
    readonly property string mainIcon: !panelShown ? "fingerprint" : finished ? "check" : (panel?.mainIcon ?? "")
    readonly property bool mainEnabled: !panelShown ? confirming === "" && !Fingerprint.working && Fingerprint.added.length < Names.FINGERS.length : finished || (panel?.mainEnabled ?? false)
    function main(): void {
        if (!panelShown)
            adding = true;
        else if (finished)
            cancel();
        else
            panel?.main();
    }
    readonly property string extraText: !panelShown ? "" : finished ? panel?.extraText ?? "" : "Cancel"
    readonly property string extraIcon: finished ? "add" : "close"
    function extra(): void {
        if (finished) {
            adding = true;
            panel?.extra();
        } else
            cancel();
    }
    // Back to the list: an enroll stops (the reader is released).
    function cancel(): void {
        if (Fingerprint.error !== "")
            Fingerprint.back();
        else if (Fingerprint.enroll !== null)
            Fingerprint.stop();
        adding = false;
    }

    implicitHeight: panelShown ? (panelLoader.item?.implicitHeight ?? 0) : body.implicitHeight

    // Another page or a closed window: the page goes, so set by hand.
    onActiveChanged: {
        Fingerprint.open = active;
        if (!active)
            adding = false;
    }
    Component.onCompleted: Fingerprint.open = active
    Component.onDestruction: Fingerprint.open = false

    Column {
        id: body
        visible: !root.none && !root.panelShown
        width: parent.width
        spacing: Look.space.lg

        FingerprintList {
            width: parent.width
            onRemove: f => root.confirming = f
        }
        // Where a finger counts: set in config.
        SettingsConfigRows {
            width: parent.width
            page: "fingerprints"
        }
    }
    Loader {
        id: panelLoader
        anchors.fill: parent
        active: root.panelShown
        sourceComponent: FingerprintPanel {
            active: root.active
        }
    }
    FingerprintNotice {
        visible: root.none
        anchors.fill: parent
        icon: "sensors_off"
        title: Fingerprint.reader === "no-fprintd" ? "fprintd isn't running" : "No fingerprint reader"
        text: Fingerprint.reader === "no-fprintd" ? "Spectra adds fingers through fprintd, and it is not on the system bus." : "fprintd is running but sees no reader. Plug one in, or check that your reader is supported by libfprint."
        tip: "On NixOS: <tt>services.fprintd.enable = true;</tt> Some readers need <tt>services.fprintd.tod</tt> with a driver."
    }
    FingerprintConfirm {
        anchors.fill: parent
        visible: root.confirming !== ""
        title: root.confirming === "all" ? "Remove all fingers?" : "Remove " + Names.finger(root.confirming) + "?"
        text: root.confirming === "all" ? "None of them will unlock the lock or the vault any more. You can add them again." : "It won't unlock the lock or the vault any more. You can add it again."
        onAccepted: {
            const f = root.confirming;
            root.confirming = "";
            if (f === "all")
                Fingerprint.removeAll();
            else
                Fingerprint.remove(f);
        }
        onCancelled: root.confirming = ""
    }
}
