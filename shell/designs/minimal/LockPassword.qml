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
// The finger (FL1): its glyph is the field's leading icon and its states
// say themselves in the same slot; the keyring step after a finger (KR1)
// turns the field into the keyring's password.
Column {
    id: password

    // The field's width (wider in the split layout).
    property real fieldWidth: Look.lockFieldWidth

    readonly property string finger: Lock.finger.status
    // The finger is asked for (its glyph shows).
    readonly property bool fingerOn: ["starting", "waiting", "reading", "no-match", "retry", "retrying", "locked-out"].includes(finger)
    // What the slot says now ({icon, tone, text, sub}), or null.
    readonly property var note: {
        if (Lock.message !== "")
            return {
                icon: "error",
                tone: "error",
                text: Lock.message,
                sub: ""
            };
        if (Lock.keyringStep)
            return {
                icon: "check_circle",
                tone: "ok",
                text: "Fingerprint accepted. The keyring is still locked.",
                sub: "Type your password to open it · Esc skips"
            };
        const left = Lock.finger.triesLeft;
        switch (finger) {
        case "reading":
            return {
                icon: "fingerprint",
                tone: "primary",
                text: "Reading your finger…",
                sub: ""
            };
        case "no-match":
            return {
                icon: "error",
                tone: "error",
                text: "No match. Try again or type your password.",
                sub: left > 0 ? (left === 1 ? "1 try left" : left + " tries left") : ""
            };
        case "retry":
            return {
                icon: "fingerprint",
                tone: "plain",
                text: Lock.finger.message !== "" ? Lock.finger.message : "Try again.",
                sub: ""
            };
        case "starting":
            return Lock.finger.slow ? {
                icon: "fingerprint",
                tone: "plain",
                text: "Fingerprint starting…",
                sub: ""
            } : null;
        case "retrying":
            return {
                icon: "info",
                tone: "plain",
                text: "Fingerprint unavailable, retrying…",
                sub: ""
            };
        case "locked-out":
            return {
                icon: "info",
                tone: "plain",
                text: "Fingerprint off after " + Lock.finger.maxTries + " tries.",
                sub: "Type your password."
            };
        }
        return null;
    }

    function toneColor(tone: string): color {
        return tone === "error" ? Theme.error : tone === "ok" ? Theme.green : tone === "primary" ? Theme.primary : Theme.onSurfaceVariant;
    }

    spacing: Look.space.sm

    // The field's frame (FieldFrame) with the dots as content and the
    // go button as its trailing part. Never takes focus.
    FieldFrame {
        id: field
        anchors.horizontalCenter: parent.horizontalCenter
        width: password.fieldWidth
        icon: Lock.keyringStep ? "key" : (password.fingerOn ? "fingerprint" : "")
        focused: password.finger === "reading" || Lock.keyringStep
        error: Lock.message !== "" || password.finger === "no-match"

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

        // Too many tries: the glyph struck out (the leading icon sits one
        // gap and half an icon left of the content).
        Rectangle {
            visible: password.finger === "locked-out" && !Lock.keyringStep
            x: -Look.space.md - Math.round((Look.icon.md + width) / 2)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(Look.icon.md * 1.2)
            height: Look.stroke.ring
            radius: height / 2
            rotation: -45
            color: Theme.onSurfaceVariant
        }

        Label {
            anchors.left: parent.left
            anchors.right: parent.right
            elide: Text.ElideRight
            anchors.verticalCenter: parent.verticalCenter
            visible: Lock.buffer.length === 0 && !Lock.busy
            role: "input"
            color: Theme.outline
            text: Lock.keyringStep ? "Password for the keyring" : (password.fingerOn && password.finger !== "locked-out" ? "Password or finger" : "Password")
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
    // keeps its last note while it fades out. A note with a second line
    // (`sub`) keeps its first to one line.
    Item {
        id: slot

        property var shown: ({
                icon: "error",
                tone: "error",
                text: "",
                sub: ""
            })
        // One line of the message (a paragraph: fixed line height).
        readonly property real lineHeight: Math.round(Look.type.body.size * Look.lineHeight)
        readonly property color tone: password.toneColor(shown.tone)

        anchors.horizontalCenter: parent.horizontalCenter
        width: password.fieldWidth
        height: Math.max(Look.icon.sm, 2 * lineHeight)
        opacity: password.note !== null ? 1 : 0
        Behavior on opacity {
            SmallAnim {}
        }

        Connections {
            target: password
            function onNoteChanged() {
                if (password.note !== null)
                    slot.shown = password.note;
            }
        }

        Row {
            id: row
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            spacing: Look.space.xs

            // Centred on the first line.
            Icon {
                id: mark
                y: Math.round((slot.lineHeight - height) / 2)
                name: slot.shown.icon
                size: Look.icon.sm
                color: slot.tone
            }
            Label {
                id: line
                // The natural widths (an elided or wrapped text reports its laid-out one).
                width: Math.ceil(Math.min(Math.max(mainWidth.advanceWidth, subWidth.advanceWidth), slot.width - mark.width - parent.spacing))
                role: "body"
                paragraph: true
                color: slot.tone
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: slot.shown.sub !== "" ? 1 : 2
                text: slot.shown.text
            }
        }

        TextMetrics {
            id: mainWidth
            font: line.font
            text: slot.shown.text
        }
        TextMetrics {
            id: subWidth
            font: sub.font
            text: slot.shown.sub
        }

        Label {
            id: sub
            x: row.x + line.x
            y: slot.lineHeight
            width: line.width
            visible: text !== ""
            role: "body"
            paragraph: true
            color: Theme.outline
            elide: Text.ElideRight
            maximumLineCount: 1
            text: slot.shown.sub
        }
    }
}
