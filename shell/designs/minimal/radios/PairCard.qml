import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../../../modules/bluetooth"
import "../blocks"

// A pairing under way (BT1), in place of the new device's row: the code
// to compare (Cancel, Pair) or to type on the device (a sweep, Cancel),
// "Pairing…" while BlueZ works, the error when it failed.
//   pairing: {path, name, icon, step, passkey, error}
//   hideNames: the device's name is left out (a share is on)
//   answer(accept)
Rectangle {
    id: root

    property var pairing: ({})
    property bool hideNames: false
    readonly property string name: hideNames ? "" : pairing.name ?? ""
    signal answer(bool accept)

    readonly property string step: pairing.step ?? "working"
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
                name: Bt.glyph(root.pairing.icon ?? "")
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
            text: root.step === "confirm" ? "Does " + (root.name || "the device") + " show this code?" : root.step === "display" ? "Type this on the keyboard, then Enter" : root.step === "failed" ? "Pairing failed" + (root.pairing.error ? " · " + root.pairing.error : "") : "Pairing…"
        }
        Label {
            visible: root.code !== "" && (root.step === "confirm" || root.step === "display")
            Layout.alignment: Qt.AlignHCenter
            role: "headlineLarge"
            tabular: true
            font.letterSpacing: Look.space.xs
            text: root.code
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
                onClicked: root.answer(false)
            }
            Button {
                visible: root.step === "confirm"
                kind: "filled"
                size: "sm"
                text: "Pair"
                onClicked: root.answer(true)
            }
        }
    }
}
