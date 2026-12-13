import QtQuick
import "../../../../core"
import "../.."
import "../../blocks"

// A shared account in an app that only uses it (178 AS1): a slim outlined
// row, "Uses your Nextcloud account alice@cloud.example.org", its line,
// Open (the owner's page; "Fix in Nextcloud" while its password is
// rejected) and this app's own switch (off: this app stops using it; the
// account and the other apps stay). Off asks first: the app drops its copy
// until it is on again and has synced.
//   ref: an AppAccounts.refs() entry; openShown: the owner's page exists
//   open(), toggled()
Rectangle {
    id: root

    property var ref: ({})
    property bool openShown: true
    property bool asking: false
    readonly property real lineHeight: Math.max(Look.control.lg, texts.implicitHeight + 2 * Look.space.sm)

    signal open
    signal toggled

    implicitHeight: lineHeight + (asking ? ask.implicitHeight + Look.space.sm : 0)
    radius: Look.radiusNormal
    color: ref.error ? Theme.errorContainer : Look.surfaceColor("low")
    border.width: Look.stroke.hairline
    border.color: ref.error ? Theme.error : Theme.outlineVariant

    Icon {
        id: glyph
        x: Look.space.md
        y: (root.lineHeight - height) / 2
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
        y: (root.lineHeight - implicitHeight) / 2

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
        y: (root.lineHeight - height) / 2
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
            onToggled: {
                if (root.ref.on === true)
                    root.asking = !root.asking;
                else
                    root.toggled();
            }
        }
    }
    Row {
        id: ask
        visible: root.asking
        anchors.left: texts.left
        anchors.right: parent.right
        anchors.rightMargin: Look.space.md
        y: root.lineHeight
        spacing: Look.space.sm

        Label {
            width: parent.width - keep.width - stop.width - 2 * parent.spacing
            anchors.verticalCenter: parent.verticalCenter
            role: "caption"
            wrapMode: Text.Wrap
            color: root.ref.error ? Theme.onErrorContainer : Theme.onSurfaceVariant
            text: "This app drops its copy until you turn it on again. The account stays."
        }
        Button {
            id: keep
            anchors.verticalCenter: parent.verticalCenter
            kind: "tonal"
            size: "sm"
            text: "Keep"
            onClicked: root.asking = false
        }
        Button {
            id: stop
            anchors.verticalCenter: parent.verticalCenter
            kind: "filled"
            size: "sm"
            text: "Stop using"
            onClicked: {
                root.asking = false;
                root.toggled();
            }
        }
    }
}
