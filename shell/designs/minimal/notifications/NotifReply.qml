import QtQuick
import ".."
import QtQuick.Layouts
import "../../../core"
import "../../../modules/notifications"
import "../blocks"

// The inline reply field that replaces a card's actions (PN3): the app's
// placeholder ("Reply to Mara…"), send while text is typed, a quiet hint.
// Enter sends, Esc closes it. The draft lives in Notifications (cards are
// rebuilt on every state push), so a rebuilt field picks it up again.
//   notification: the notification replied to
//   fill:         the field's colour (higher inside a tonal card)
ColumnLayout {
    id: root

    required property var notification
    property color fill: Look.surfaceColor("high")

    spacing: Look.space.xs

    Field {
        id: field
        Layout.fillWidth: true
        icon: "reply"
        placeholder: Notifications.replyPlaceholder(root.notification)
        submitIcon: "send"
        fill: root.fill
        onTextChanged: Notifications.replyDraft = text
        onAccepted: Notifications.sendReply()
        onKeyPressed: event => {
            if (event.key !== Qt.Key_Escape)
                return;
            event.accepted = true;
            Notifications.endReply();
        }
    }

    Label {
        Layout.fillWidth: true
        role: "caption"
        color: Theme.outline
        elide: Text.ElideRight
        text: "Enter sends · Esc closes the field"
    }

    Component.onCompleted: {
        field.text = Notifications.replyDraft;
        field.forceActiveFocus();
        field.input.cursorPosition = field.text.length;
    }
}
