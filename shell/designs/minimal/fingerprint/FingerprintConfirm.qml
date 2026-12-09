import QtQuick
import QtQuick.Layouts
import "../../../core"
import ".."
import "../blocks"

// The confirm over the window before a finger (or all) is removed.
// Enter removes, Esc cancels (the view's keys).
//   title, text; accepted(), cancelled()
Item {
    id: root

    property string title: ""
    property string text: ""

    signal accepted
    signal cancelled

    Rectangle {
        anchors.fill: parent
        color: Theme.scrim
        opacity: FingerprintLook.scrim

        MouseArea {
            anchors.fill: parent
            onClicked: root.cancelled()
        }
    }
    Surface {
        anchors.centerIn: parent
        width: FingerprintLook.confirm
        implicitHeight: col.implicitHeight + 2 * Look.space.xl
        level: "highest"
        radius: Look.radiusLarge
        floating: true

        MouseArea {
            anchors.fill: parent
        }
        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: Look.space.xl
            spacing: Look.space.md

            Label {
                role: "headline"
                text: root.title
            }
            Label {
                Layout.fillWidth: true
                paragraph: true
                wrapMode: Text.Wrap
                color: Theme.onSurfaceVariant
                text: root.text
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: Look.space.sm

                Button {
                    kind: "tonal"
                    text: "Cancel"
                    onClicked: root.cancelled()
                }
                Button {
                    text: "Remove"
                    fill: Theme.errorContainer
                    contentColor: Theme.onErrorContainer
                    onClicked: root.accepted()
                }
            }
        }
    }
}
