import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/fingerprint"
import "../../../modules/fingerprint/names.js" as Names
import ".."
import "../blocks"

// FE1, the scan: the print whose ridges light per stage from the centre
// out (peach for a moment on a retry hint, green when done), the
// finger's name, "n of N" and the hint line (two fixed lines, so nothing
// jumps), then the buttons. The state is the daemon's (Fingerprint).
//   cancel(), done(), another(): the buttons; buttons: false hides them
ColumnLayout {
    id: root

    signal cancel
    signal done
    signal another
    // false: the host draws the buttons (the welcome's action row).
    property bool buttons: true

    readonly property var p: Fingerprint.enroll
    readonly property string error: Fingerprint.error
    readonly property int stages: (p?.stages ?? 0) > 0 ? p.stages : FingerprintLook.stagesUnknown
    readonly property bool finished: p?.done === true
    readonly property var hint: Names.hint(p, error, Fingerprint.swipe)
    // A retry hint tints the lit ridges for a moment.
    property bool warned: false

    readonly property int hints: p?.hints ?? 0
    onHintsChanged: flash()
    Component.onCompleted: flash()
    function flash(): void {
        warned = hint.tint === "warn";
        if (warned)
            warnTimer.restart();
    }
    Timer {
        id: warnTimer
        interval: FingerprintLook.hintMs
        onTriggered: root.warned = false
    }

    spacing: Look.space.md

    Item {
        Layout.fillHeight: true
    }
    FingerprintPrint {
        Layout.alignment: Qt.AlignHCenter
        width: FingerprintLook.printSize
        height: Math.round(FingerprintLook.printSize * 1.2)
        stages: root.stages
        lit: root.finished ? root.stages : (root.p?.stage ?? 0)
        on: root.finished ? Theme.green : root.warned ? Theme.peach : Theme.primary
        off: root.error === "duplicate" ? Theme.errorContainer : Theme.surfaceContainerHighest
    }
    Label {
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: Look.space.sm
        role: "headline"
        text: Names.finger(root.p?.finger) + (root.finished ? " added" : "")
    }
    Label {
        Layout.alignment: Qt.AlignHCenter
        role: "bodyStrong"
        tabular: true
        color: Theme.onSurfaceVariant
        text: (root.finished ? root.stages : (root.p?.stage ?? 0)) + " of " + root.stages
    }
    Row {
        id: hintLine
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: FingerprintLook.text
        Layout.preferredHeight: Look.control.md
        spacing: Look.space.xs

        readonly property color tint: root.hint.tint === "ok" ? Theme.green : root.hint.tint === "warn" ? Theme.peach : root.hint.tint === "err" ? Theme.error : Theme.onSurfaceVariant
        readonly property string glyph: root.hint.tint === "ok" ? "check_circle" : root.hint.tint === "warn" ? "info" : root.hint.tint === "err" ? "error" : ""

        Icon {
            visible: hintLine.glyph !== ""
            name: hintLine.glyph
            size: Look.icon.sm
            color: hintLine.tint
        }
        Label {
            width: Math.min(implicitWidth, FingerprintLook.text - Look.icon.sm - hintLine.spacing)
            paragraph: true
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            color: hintLine.tint
            text: root.hint.text
        }
    }
    Item {
        Layout.fillHeight: true
    }
    RowLayout {
        Layout.alignment: Qt.AlignRight
        spacing: Look.space.sm
        visible: root.buttons

        Button {
            visible: !root.finished && root.error === ""
            kind: "tonal"
            text: "Cancel"
            onClicked: root.cancel()
        }
        Button {
            visible: root.error !== ""
            kind: "tonal"
            text: "Back"
            onClicked: root.cancel()
        }
        Button {
            visible: root.error === "duplicate" || root.error === "failed"
            text: root.error === "duplicate" ? "Try another finger" : "Try again"
            onClicked: root.error === "duplicate" ? root.another() : Fingerprint.retry()
        }
        Button {
            visible: root.finished
            kind: "tonal"
            text: "Add another"
            onClicked: root.another()
        }
        Button {
            visible: root.finished
            text: "Done"
            onClicked: root.done()
        }
    }
}
