import QtQuick
import "../../../core"
import "../blocks"
import ".."

// The line under the field: PAM's own texts (pam_fprintd's finger prompt
// and errors), the wait until the password opens, a wrong password.
//   icon, text, sub (a quieter second line), tone: "info" | "primary" | "error"
Row {
    id: root

    property string icon: ""
    property string text: ""
    property string sub: ""
    property string tone: "info"

    readonly property color ink: tone === "error" ? Theme.error : tone === "primary" ? Theme.primary : Theme.onSurfaceVariant

    width: parent?.width ?? 0
    height: Math.max(PolkitLook.slotMin, words.height)
    spacing: Look.space.sm
    visible: text !== ""

    Icon {
        id: glyph
        visible: root.icon !== ""
        y: 1
        name: root.icon
        size: Look.icon.sm
        filled: true
        color: root.ink
    }
    Column {
        id: words
        width: root.width - (glyph.visible ? glyph.width + root.spacing : 0)

        Label {
            width: parent.width
            role: "body"
            color: root.ink
            wrapMode: Text.Wrap
            text: root.text
        }
        Label {
            visible: root.sub !== ""
            width: parent.width
            role: "body"
            color: Theme.outline
            wrapMode: Text.Wrap
            text: root.sub
        }
    }
}
