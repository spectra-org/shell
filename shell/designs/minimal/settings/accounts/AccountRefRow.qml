import QtQuick
import "../../../../core"
import "../.."
import "../../blocks"

// A shared account in an app that only uses it (178 AS1): a slim outlined
// row, "Uses your Nextcloud account alice@cloud.example.org", its line,
// Open (the owner's page; "Fix in Nextcloud" while its password is
// rejected) and this app's own switch (off: this app stops using it; the
// account and the other apps stay).
//   ref: an AppAccounts.refs() entry; openShown: the owner's page exists
//   open(), toggled()
Rectangle {
    id: root

    property var ref: ({})
    property bool openShown: true

    signal open
    signal toggled

    implicitHeight: Math.max(Look.control.lg, texts.implicitHeight + 2 * Look.space.sm)
    radius: Look.radiusNormal
    color: ref.error ? Theme.errorContainer : Look.surfaceColor("low")
    border.width: Look.stroke.hairline
    border.color: ref.error ? Theme.error : Theme.outlineVariant

    Icon {
        id: glyph
        x: Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        name: root.ref.error ? "link_off" : "link"
        size: Look.icon.md
        color: root.ref.error ? Theme.error : Theme.primary
    }
    Column {
        id: texts
        anchors.left: glyph.right
        anchors.leftMargin: Look.space.md
        anchors.right: controls.left
        anchors.rightMargin: Look.space.md
        anchors.verticalCenter: parent.verticalCenter

        Label {
            width: parent.width
            role: "body"
            elide: Text.ElideRight
            color: root.ref.error ? Theme.onErrorContainer : Theme.onSurface
            text: (root.ref.title ?? "") + (root.ref.who ? " " + root.ref.who : "")
        }
        Label {
            width: parent.width
            role: "caption"
            wrapMode: Text.Wrap
            color: root.ref.error ? Theme.onErrorContainer : Theme.onSurfaceVariant
            text: root.ref.sub ?? ""
        }
    }
    Row {
        id: controls
        anchors.right: parent.right
        anchors.rightMargin: Look.space.md
        anchors.verticalCenter: parent.verticalCenter
        spacing: Look.space.md

        Button {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.openShown && (root.ref.button ?? "") !== ""
            kind: root.ref.error ? "filled" : "tonal"
            size: "sm"
            icon: "arrow_forward"
            text: root.ref.button ?? ""
            onClicked: root.open()
        }
        Switch {
            anchors.verticalCenter: parent.verticalCenter
            checked: root.ref.on === true
            accessibleName: "Use it in this app"
            onToggled: root.toggled()
        }
    }
}
