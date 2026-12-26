import QtQuick
import QtQuick.Layouts
import ".."
import "../../../core"
import "../blocks"
import "glyphs.js" as G

// One network in the Wi-Fi popout: a row (bars, name, "Saved", a lock);
// opened (a click), a card: a new secured network asks for the password
// (masked, a show toggle, Cancel and Connect; Enter connects), a saved one
// offers Forget and Connect. An open network connects on the click alone.
// The password lives in the field only: it goes to NetworkManager on
// Connect and is gone when the popout closes.
//   entry:  {name, signal, secure, known}
//   hideNames: the name reads "Hidden while sharing" (Settings during a share)
//   open:   drawn as the card
//   wrong:  the last try failed for the password (the card in error)
//   picked(): the row was clicked; connect(psk), forget(), cancel()
Item {
    id: root

    property var entry: ({})
    property bool open: false
    property bool hideNames: false
    property bool wrong: false
    // Show the typed password (gallery: the wrong-password board).
    property bool reveal: false
    property string typed: ""
    // false: the host draws Connect (the welcome's action row); the line
    // under the field then always keeps its place: `note`, or the error.
    property bool buttons: true
    property string note: ""
    signal picked
    signal connect(string psk)
    signal forget
    signal cancel

    readonly property bool asks: (entry.secure ?? false) && !(entry.known ?? false)

    implicitHeight: open ? card.implicitHeight : Look.control.sm

    // Rows outlive their card (NetModel): a closed one forgets what was typed.
    onOpenChanged: if (!open) {
        field.text = "";
        reveal = false;
    }

    function focusField(): void {
        field.forceActiveFocus();
    }
    function submit(): void {
        if (!asks || field.text !== "")
            connect(asks ? field.text : "");
    }

    // The closed row.
    Rectangle {
        visible: !root.open
        anchors.fill: parent
        radius: Look.radiusSmall
        color: area.containsMouse ? Qt.alpha(Theme.onSurface, Look.stateLayer.hover) : "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Look.space.sm
            anchors.rightMargin: Look.space.sm
            spacing: Look.space.md

            Icon {
                name: G.wifiBars(root.entry.signal ?? 0)
                size: Look.icon.md
                filled: true
                color: Theme.onSurfaceVariant
            }
            Label {
                Layout.fillWidth: true
                role: "body"
                elide: Text.ElideRight
                text: root.hideNames ? "Hidden while sharing" : root.entry.name ?? ""
            }
            Label {
                visible: root.entry.known ?? false
                role: "caption"
                color: Theme.onSurfaceVariant
                text: "Saved"
            }
            Icon {
                name: "lock"
                size: Look.icon.sm
                filled: true
                color: Theme.outline
                opacity: (root.entry.secure ?? false) ? 1 : 0
            }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.picked()
        }
    }

    // The opened card.
    Rectangle {
        id: card
        visible: root.open
        width: parent.width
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
                    name: G.wifiBars(root.entry.signal ?? 0)
                    size: Look.icon.md
                    filled: true
                    color: Theme.onSurface
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label {
                        Layout.fillWidth: true
                        role: "bodyStrong"
                        elide: Text.ElideRight
                        text: root.hideNames ? "Hidden while sharing" : root.entry.name ?? ""
                    }
                    Label {
                        visible: !root.asks
                        role: "caption"
                        color: Theme.onSurfaceVariant
                        text: (root.entry.signal ?? 0) > 0 ? ((root.entry.signal ?? 0) < 0.3 ? "Saved · weak signal" : "Saved") : "Saved · not in range"
                    }
                }
                Icon {
                    visible: root.entry.secure ?? false
                    name: "lock"
                    size: Look.icon.sm
                    filled: true
                    color: Theme.outline
                }
            }

            Item {
                visible: root.asks
                Layout.fillWidth: true
                implicitHeight: field.implicitHeight

                Field {
                    id: field
                    anchors.fill: parent
                    password: !root.reveal
                    error: root.wrong
                    fill: Theme.surface
                    placeholder: "Password"
                    text: root.typed
                    onAccepted: if (field.text !== "")
                        root.connect(field.text)
                }
                IconButton {
                    anchors.right: parent.right
                    anchors.rightMargin: Look.space.xs
                    anchors.verticalCenter: parent.verticalCenter
                    kind: "plain"
                    size: "sm"
                    icon: root.reveal ? "visibility_off" : "visibility"
                    accessibleName: root.reveal ? "Hide the password" : "Show the password"
                    onClicked: root.reveal = !root.reveal
                }
            }
            RowLayout {
                visible: root.wrong || !root.buttons
                Layout.preferredHeight: Look.icon.md
                Layout.fillWidth: true
                Layout.leftMargin: Look.space.xs
                spacing: Look.space.sm
                Icon {
                    visible: root.wrong
                    name: "error"
                    size: Look.icon.sm
                    filled: true
                    color: Theme.error
                }
                Label {
                    Layout.fillWidth: true
                    role: "label"
                    elide: Text.ElideRight
                    color: root.wrong ? Theme.error : Theme.onSurfaceVariant
                    text: root.wrong ? "Wrong password. Try again." : root.note
                }
            }

            RowLayout {
                visible: root.buttons
                Layout.fillWidth: true
                spacing: Look.space.sm

                Button {
                    visible: !root.asks
                    kind: "tonal"
                    size: "sm"
                    icon: "delete"
                    text: "Forget"
                    onClicked: root.forget()
                }
                Item {
                    Layout.fillWidth: true
                }
                Button {
                    visible: root.asks
                    kind: "tonal"
                    size: "sm"
                    text: "Cancel"
                    onClicked: root.cancel()
                }
                Button {
                    kind: "filled"
                    size: "sm"
                    text: "Connect"
                    onClicked: root.connect(root.asks ? field.text : "")
                }
            }
        }
    }
}
