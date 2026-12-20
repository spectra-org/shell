import QtQuick
import "../../../core"
import ".."
import "../blocks"

// A notice line on the Displays page: a glyph, the text, maybe a button.
//   kind: "warn" (a yellow tint) | "error"; icon, text, action; act()
Rectangle {
    id: root

    property string kind: "warn"
    property string icon: kind === "error" ? "error" : "warning"
    property string text: ""
    property string action: ""

    signal act

    width: parent?.width ?? 0
    height: visible ? Math.max(Look.control.lg - Look.space.xs, words.implicitHeight + 2 * Look.space.sm) : 0
    radius: Look.radiusSmall
    color: kind === "error" ? Theme.errorContainer : Qt.tint(Theme.surfaceContainer, Qt.alpha(Theme.yellow, 0.14))

    Icon {
        id: glyph
        anchors.verticalCenter: parent.verticalCenter
        x: Look.space.md
        name: root.icon
        size: Look.icon.md
        color: root.kind === "error" ? Theme.onErrorContainer : Theme.yellow
    }
    Label {
        id: words
        anchors.left: glyph.right
        anchors.leftMargin: Look.space.sm
        anchors.right: button.visible ? button.left : parent.right
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        role: "bodySmall"
        wrapMode: Text.Wrap
        color: root.kind === "error" ? Theme.onErrorContainer : Theme.onSurface
        text: root.text
    }
    Button {
        id: button
        visible: root.action !== ""
        anchors.right: parent.right
        anchors.rightMargin: Look.space.sm
        anchors.verticalCenter: parent.verticalCenter
        kind: "tonal"
        size: "sm"
        icon: "content_copy"
        text: root.action
        onClicked: root.act()
    }
}
