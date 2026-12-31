import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../blocks"
import "glyphs.js" as G

// A pairing under way (BT1), in place of the new device's row: the code
// to compare (Cancel, Pair), to type on the device (a sweep, Cancel), a
// field for the device's PIN or the code it shows (Cancel, Pair),
// "Pairing…" while BlueZ works, the error when it failed.
//   pairing: {path, name, icon, step, passkey, error}
//   hideNames: the device's name is left out (a share is on)
//   typed: text in the field (gallery)
//   answer(accept, pin): pin is the field's text ("" for a code)
//   asking(): the field shows (the popout pins itself and it takes focus)
Rectangle {
    id: root

    property var pairing: ({})
    property bool hideNames: false
    readonly property string name: hideNames ? "" : pairing.name ?? ""
    property string typed: ""
    signal answer(bool accept, string pin)
    signal asking

    readonly property string step: pairing.step ?? "working"
    // The device wants a PIN (a legacy one) or the code it shows typed here.
    readonly property bool entering: step === "pin" || step === "passkey"
    onEnteringChanged: if (entering) {
        field.text = root.typed;
        root.asking();
    }
    Component.onCompleted: if (entering) {
        field.text = root.typed;
        root.asking();
    }

    function focusField(): void {
        field.forceActiveFocus();
    }
    function submit(): void {
        if (!entering)
            root.answer(true, "");
        else if (field.text !== "")
            root.answer(true, field.text);
    }
    readonly property string code: {
        const p = pairing.passkey;
        if (p === null || p === undefined)
            return "";
        const s = String(p).padStart(6, "0");
        return s.slice(0, 3) + " " + s.slice(3);
    }

    implicitHeight: body.implicitHeight + 2 * Look.space.sm
    radius: Look.radiusSmall
    color: Theme.surfaceContainerHigh

    ColumnLayout {
        id: body
        x: Look.space.sm
        y: Look.space.sm
        width: parent.width - 2 * Look.space.sm
        spacing: Look.space.sm

        RowLayout {
            Layout.fillWidth: true
            spacing: Look.space.md
            Icon {
                name: G.device(root.pairing.icon ?? "")
                size: Look.icon.md
                filled: true
                color: Theme.onSurface
            }
            Label {
                Layout.fillWidth: true
                role: "bodyStrong"
                elide: Text.ElideRight
                text: root.hideNames ? "Hidden while sharing" : root.name || "Bluetooth device"
            }
        }
        Label {
            Layout.fillWidth: true
            Layout.leftMargin: Look.space.xs
            role: "label"
            wrapMode: Text.Wrap
            color: root.step === "failed" ? Theme.error : Theme.onSurfaceVariant
            text: root.step === "confirm" ? "Does " + (root.name || "the device") + " show this code?" : root.step === "display" ? "Type this on the keyboard, then Enter" : root.step === "pin" ? "Enter the PIN of " + (root.name || "the device") + " (often 0000)" : root.step === "passkey" ? "Enter the code " + (root.name || "the device") + " shows" : root.step === "failed" ? "Pairing failed" + (root.pairing.error ? " · " + root.pairing.error : "") : "Pairing…"
        }
        Label {
            visible: root.code !== "" && (root.step === "confirm" || root.step === "display")
            Layout.alignment: Qt.AlignHCenter
            role: "headlineLarge"
            tabular: true
            font.letterSpacing: Look.space.xs
            text: root.code
        }
        Field {
            id: field
            visible: root.entering
            Layout.fillWidth: true
            fill: Theme.surface
            placeholder: root.step === "pin" ? "PIN" : "Code"
            onAccepted: root.submit()
        }
        Sweep {
            visible: root.step === "display" || root.step === "working"
            Layout.fillWidth: true
        }
        RowLayout {
            visible: root.step !== "failed"
            Layout.fillWidth: true
            spacing: Look.space.sm
            Item {
                Layout.fillWidth: true
            }
            Button {
                kind: "tonal"
                size: "sm"
                text: "Cancel"
                onClicked: root.answer(false, "")
            }
            Button {
                visible: root.step === "confirm" || root.entering
                enabled: !root.entering || field.text !== ""
                kind: "filled"
                size: "sm"
                text: "Pair"
                onClicked: root.submit()
            }
        }
    }
}
