pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../../core"
import "../../../modules/fingerprint"
import "../../../modules/fingerprint/names.js" as Names
import ".."
import "../blocks"

// FH1's "Add a finger" menu: the ten fingers by hand, the added ones
// disabled (the menu can't pick one twice). Keys: ↑/↓, Enter, Esc.
//   current: the highlighted finger's index in Names.FINGERS
//   picked(finger), dismissed()
Surface {
    id: root

    property int current: firstFree(0, 1)

    signal picked(string finger)
    signal dismissed

    function free(i: int): bool {
        return !Fingerprint.added.includes(Names.FINGERS[i]);
    }
    // The next free finger from `i` on, walking by `step`; -1 when none.
    function firstFree(i: int, step: int): int {
        for (let k = 0; k < Names.FINGERS.length; k++) {
            const j = (i + step * k + 10 * Names.FINGERS.length) % Names.FINGERS.length;
            if (free(j))
                return j;
        }
        return -1;
    }
    function move(step: int): void {
        if (current >= 0)
            current = firstFree(current + step, step);
    }
    function pick(): void {
        if (current >= 0)
            picked(Names.FINGERS[current]);
    }

    level: "highest"
    radius: Look.radiusNormal
    floating: true
    width: FingerprintLook.menu
    implicitHeight: col.implicitHeight + 2 * Look.space.sm

    ColumnLayout {
        id: col
        anchors.fill: parent
        anchors.margins: Look.space.sm
        spacing: 0

        Repeater {
            model: Names.FINGERS

            ColumnLayout {
                id: item
                required property string modelData
                required property int index
                readonly property bool isFree: root.free(index)

                Layout.fillWidth: true
                spacing: 0

                Label {
                    visible: item.index % 5 === 0
                    Layout.leftMargin: Look.space.md
                    Layout.topMargin: Look.space.xs
                    role: "caption"
                    font.weight: Font.Medium
                    color: Theme.outline
                    text: item.index === 0 ? "LEFT HAND" : "RIGHT HAND"
                }
                ListRow {
                    Layout.fillWidth: true
                    implicitHeight: Look.control.sm
                    radius: Look.radiusFull
                    enabled: item.isFree
                    lit: root.current === item.index
                    Accessible.name: Names.short(item.modelData)
                    onClicked: root.picked(item.modelData)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Look.space.md
                        anchors.rightMargin: Look.space.md
                        spacing: Look.space.md

                        Icon {
                            name: "front_hand"
                            size: Look.icon.md
                            color: item.isFree ? Theme.onSurfaceVariant : Theme.outline
                        }
                        Label {
                            Layout.fillWidth: true
                            color: item.isFree ? Theme.onSurface : Theme.outline
                            text: Names.short(item.modelData)
                        }
                        Label {
                            visible: !item.isFree
                            role: "caption"
                            color: Theme.outline
                            text: "added"
                        }
                    }
                }
            }
        }
    }
}
