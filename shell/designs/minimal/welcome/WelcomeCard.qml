import QtQuick
import "../../../core"
import "../../../modules/welcome"
import ".."
import "../blocks"

// The stepper's one big card (WL1): the step's glyph, title and text, what
// it shows, then Back / Skip / the step's button (Continue, an app's own
// sign-in, Done).
Surface {
    id: root

    readonly property string step: Welcome.current
    readonly property var words: Welcome.words(step)
    readonly property bool acts: words.action !== "" && !Welcome.stepDone(step)

    function primary(): void {
        if (step === "done")
            Welcome.finish();
        else if (acts)
            Welcome.act();
        else
            Welcome.next();
    }

    implicitHeight: column.implicitHeight + 2 * Look.space.xxl
    radius: Look.radiusLarge
    level: "normal"
    floating: true

    Column {
        id: column
        anchors.fill: parent
        anchors.margins: Look.space.xxl
        spacing: Look.space.lg

        Rectangle {
            width: 2 * Look.control.md
            height: width
            radius: width / 2
            color: Theme.primaryContainer

            Icon {
                anchors.centerIn: parent
                name: root.words.icon
                size: Look.icon.xl
                color: Theme.onPrimaryContainer
            }
        }
        Label {
            width: parent.width
            role: "headlineLarge"
            text: root.words.title
            wrapMode: Text.Wrap
        }
        Label {
            width: parent.width
            visible: root.words.sub !== ""
            role: "body"
            color: Theme.onSurfaceVariant
            text: root.words.sub
            wrapMode: Text.Wrap
        }

        WelcomeBody {}

        Item {
            width: parent.width
            height: Look.control.md

            Button {
                anchors.left: parent.left
                visible: Welcome.index > 0
                kind: "tonal"
                text: "Back"
                onClicked: Welcome.back()
            }
            Row {
                anchors.right: parent.right
                spacing: Look.space.sm

                Button {
                    visible: root.step !== "done" && root.step !== "hello"
                    kind: "tonal"
                    text: "Skip"
                    onClicked: Welcome.skip()
                }
                Button {
                    kind: "filled"
                    icon: root.acts ? "open_in_new" : ""
                    text: root.step === "done" ? "Done" : root.acts ? root.words.action : root.step === "hello" ? "Start" : "Continue"
                    onClicked: root.primary()
                }
            }
        }
    }
}
