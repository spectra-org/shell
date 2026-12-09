import QtQuick
import "../../core"
import "../../modules/lock"
import "blocks"

// The lock's password field. Display only: there is no TextInput,
// so nothing but Lock.buffer ever holds the password, and the keys keep
// going through view's Keys handler. The pill shows one dot per typed key
// (never the text). Checking (Lock.busy): the dots pulse in primary.
// Wrong (Lock.message): an error ring and the message in error below, in
// a two-line slot that is always there, so nothing moves.
Column {
    id: password

    // The field's width (wider in the split layout).
    property real fieldWidth: Look.lockFieldWidth

    spacing: Look.space.sm

    // The field's frame (FieldFrame) with the dots as content and the
    // go button as its trailing part. Never takes focus.
    FieldFrame {
        id: field
        anchors.horizontalCenter: parent.horizontalCenter
        width: password.fieldWidth
        error: Lock.message !== ""

        readonly property bool canGo: Lock.buffer.length > 0 && !Lock.busy && !Lock.unlocking

        // Mouse only: never takes focus, so keys stay with the view.
        // Always laid out (faded), so the dots don't shift.
        trailing: IconButton {
            size: "sm"
            opacity: field.canGo ? 1 : 0
            enabled: field.canGo
            kind: "filled"
            icon: "arrow_forward"
            accessibleName: "Unlock"
            activeFocusOnTab: false
            onClicked: Lock.submit()
            Behavior on opacity {
                SmallAnim {}
            }
        }

        Label {
            anchors.left: parent.left
            anchors.right: parent.right
            elide: Text.ElideRight
            anchors.verticalCenter: parent.verticalCenter
            visible: Lock.buffer.length === 0 && !Lock.busy
            role: "input"
            color: Theme.outline
            // The finger's state, plainly, until the mockup's indicator (FL).
            text: {
                switch (Lock.finger.status) {
                case "waiting":
                    return "Password or fingerprint";
                case "no-match":
                    return "Fingerprint not recognised";
                case "locked-out":
                    return "Password (fingerprint: too many tries)";
                default:
                    return "Password";
                }
            }
        }

        // Clipped; once the dots overflow, the newest stay in view.
        Item {
            id: dotBox
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: Look.lockDot
            clip: true

            Row {
                id: dots
                x: Math.min(0, dotBox.width - width)
                spacing: Look.lockDotGap

                SequentialAnimation on opacity {
                    running: Lock.busy
                    loops: Animation.Infinite
                    onRunningChanged: if (!running)
                        dots.opacity = 1
                    NumberAnimation {
                        to: 0.35
                        duration: 500
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        to: 1
                        duration: 500
                        easing.type: Easing.InOutSine
                    }
                }

                Repeater {
                    model: Lock.buffer.length

                    Rectangle {
                        width: Look.lockDot
                        height: Look.lockDot
                        radius: Look.radiusFull
                        color: Lock.busy ? Theme.primary : Theme.onSurface
                        Behavior on color {
                            SmallColorAnim {}
                        }
                    }
                }
            }
        }
    }

    // The message's slot: always laid out at two lines, so a message never
    // moves the clock, date or field and a PAM lockout's countdown still
    // fits. It fades in and out, wraps and elides at the field's width and
    // keeps its last text while it fades out.
    Item {
        id: slot

        property string shown: ""
        // One line of the message (a paragraph: fixed line height).
        readonly property real lineHeight: Math.round(Look.type.body.size * Look.lineHeight)

        anchors.horizontalCenter: parent.horizontalCenter
        width: password.fieldWidth
        height: Math.max(Look.icon.sm, 2 * lineHeight)
        opacity: Lock.message !== "" ? 1 : 0
        Behavior on opacity {
            SmallAnim {}
        }

        Connections {
            target: Lock
            function onMessageChanged() {
                if (Lock.message !== "")
                    slot.shown = Lock.message;
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            spacing: Look.space.xs

            // Centred on the first line.
            Icon {
                id: mark
                y: Math.round((slot.lineHeight - height) / 2)
                name: "error"
                size: Look.icon.sm
                color: Theme.error
            }
            Label {
                id: line
                width: Math.min(implicitWidth, slot.width - mark.width - parent.spacing)
                role: "body"
                paragraph: true
                color: Theme.error
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: 2
                text: slot.shown
            }
        }
    }
}
