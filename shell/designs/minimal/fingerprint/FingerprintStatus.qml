import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/fingerprint"
import ".."
import "../blocks"

// The window's status line: the reader and how to scan, or why there is
// none, and the key that leaves the page. One fixed line at the bottom.
//   page: Fingerprint.page
Item {
    id: root

    property string page: Fingerprint.page

    readonly property var line: {
        switch (page) {
        case "none":
            return Fingerprint.reader === "no-fprintd" ? ["sensors_off", "fprintd isn't running"] : ["sensors_off", "no reader"];
        case "busy":
            return ["hourglass_top", "net.reactivated.Fprint.Error.AlreadyInUse"];
        case "permission":
            return ["lock", "polkit: not authorized"];
        }
        const dev = Fingerprint.info.device || "Fingerprint reader";
        return ["fingerprint", dev + " · " + (Fingerprint.swipe ? "swipe reader" : "press reader")];
    }

    implicitHeight: FingerprintLook.status

    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: Look.stroke.hairline
        color: Theme.outlineVariant
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Look.space.lg
        anchors.rightMargin: Look.space.lg
        spacing: Look.space.sm

        Icon {
            name: root.line[0]
            size: Look.icon.sm
            color: Theme.outline
        }
        Label {
            Layout.fillWidth: true
            role: "bodySmall"
            elide: Text.ElideRight
            color: Theme.outline
            text: root.line[1]
        }
        Label {
            role: "bodySmall"
            color: Theme.outline
            text: root.page === "scan" ? "Esc cancel" : root.page === "permission" ? "Esc back" : "Esc close"
        }
    }
}
