import QtQuick
import "../../../core"
import "../blocks"
import ".."

// The answer field: dots unless PAM shows the answer (an OTP), an eye to
// show the typed text, a fingerprint glyph in primary while PAM waits for
// the reader (no typing then). The text leaves only through accepted(text),
// and the field is emptied in the same step: no copy stays in a binding.
//   placeholder, finger, error, enabled, visibleText (PAM echoes)
//   accepted(text), typed()
FocusScope {
    id: root

    property string placeholder: ""
    property bool finger: false
    property bool error: false
    property bool visibleText: false
    property bool reveal: false

    signal accepted(string text)
    signal typed

    function take(): void {
        const t = input.text;
        input.text = "";
        root.reveal = false;
        root.accepted(t);
    }
    function clear(): void {
        input.text = "";
    }

    width: parent?.width ?? 0
    height: Look.control.lg
    opacity: finger ? 0.75 : 1

    FieldFrame {
        anchors.fill: parent
        focus: true
        icon: root.finger ? "fingerprint" : "password"
        error: root.error
        focused: root.finger || input.activeFocus

        trailing: [
            IconButton {
                visible: !root.finger && !root.visibleText
                anchors.verticalCenter: parent.verticalCenter
                size: "sm"
                kind: "plain"
                icon: root.reveal ? "visibility_off" : "visibility"
                accessibleName: root.reveal ? "Hide the text" : "Show the text"
                activeFocusOnTab: false
                onClicked: root.reveal = !root.reveal
            }
        ]

        TextInput {
            id: input
            focus: true
            enabled: root.enabled && !root.finger
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            color: Theme.onSurface
            selectionColor: Theme.primary
            selectedTextColor: Theme.onPrimary
            font.family: Look.fontFamily
            font.pixelSize: Look.type.input.size
            font.weight: Look.type.input.weight
            font.variableAxes: ({
                    "wght": Look.type.input.weight
                })
            echoMode: root.visibleText || root.reveal ? TextInput.Normal : TextInput.Password
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            onAccepted: root.take()
            onTextChanged: if (text !== "")
                root.typed()

            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: input.text.length === 0 && !input.preeditText
                text: root.placeholder
                textFormat: Text.PlainText
                color: Theme.outline
                font: input.font
                elide: Text.ElideRight
            }
        }
    }
}
