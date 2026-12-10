import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"

// The stepper (WL1): a scrim over the monitor (Hyprland blurs behind it),
// the progress dots, the card and the hint. Esc closes it for this
// session; Enter is the card's main button.
Item {
    id: root

    Keys.onEscapePressed: Welcome.close()
    Keys.onReturnPressed: card.primary()
    Keys.onEnterPressed: card.primary()

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        opacity: 0.5

        MouseArea {
            anchors.fill: parent
        }
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 2 * Look.space.xxl, 35 * Look.space.lg)
        spacing: Look.space.xl

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Look.space.sm

            Repeater {
                model: Welcome.steps

                Rectangle {
                    required property int index
                    width: index === Welcome.index ? Look.space.xl : Look.space.sm
                    height: Look.space.sm
                    radius: height / 2
                    color: index <= Welcome.index ? Theme.primary : Theme.outlineVariant
                }
            }
        }

        WelcomeCard {
            id: card
            width: parent.width
        }

        Item {
            width: parent.width
            height: Look.control.sm

            Label {
                anchors.left: parent.left
                anchors.right: skipAll.left
                anchors.rightMargin: Look.space.sm
                anchors.verticalCenter: parent.verticalCenter
                role: "bodySmall"
                color: Theme.onSurfaceVariant
                elide: Text.ElideRight
                text: "Step " + (Welcome.index + 1) + " of " + Welcome.steps.length + " · Esc closes, the launcher's \"Welcome\" brings it back"
            }
            Button {
                id: skipAll
                anchors.right: parent.right
                visible: Welcome.current !== "done"
                kind: "tonal"
                size: "sm"
                text: "Skip all"
                onClicked: Welcome.skipAll()
            }
        }
    }
}
