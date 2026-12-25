import QtQuick
import "../../../core"
import ".."
import "../blocks"

// A drop-down pill (resolution, refresh, scale, mirror): the value and a
// chevron; a click opens the list under it (above it with `up`, or when it
// does not fit below), a pick closes it. The open list sits on the window's
// top layer, so no scroll view clips it and no row covers it; a click
// anywhere else, the wheel or Escape closes it.
//   options: [{text, value}]; value: the current one; icon: a leading glyph
//   none: the text when no option is the value
//   up: open upwards; open: (read) the list shows; close(); picked(value)
Item {
    id: root

    property var options: []
    property var value
    property string icon: ""
    property string none: "—"
    property bool up: false
    readonly property bool open: layer.shown
    readonly property var current: options.find(o => JSON.stringify(o.value) === JSON.stringify(value)) ?? null

    signal picked(var value)

    property Item _focusBefore: null
    function close(): void {
        if (!layer.shown)
            return;
        const had = layer.activeFocus;
        layer.shown = false;
        if (had && _focusBefore)
            _focusBefore.forceActiveFocus();
        _focusBefore = null;
    }
    function toggle(): void {
        if (layer.shown) {
            close();
            return;
        }
        const top = root.Window.contentItem;
        if (!top)
            return;
        const p = root.mapToItem(top, 0, 0);
        const h = list.height;
        const below = p.y + root.height + Look.space.xs;
        const above = p.y - h - Look.space.xs;
        const fitsBelow = below + h <= top.height;
        list.x = Math.max(0, p.x + root.width - list.width);
        list.y = (root.up || !fitsBelow) && above >= 0 ? above : below;
        _focusBefore = root.Window.activeFocusItem;
        layer.shown = true;
        layer.forceActiveFocus();
    }

    implicitWidth: row.implicitWidth + Look.space.md + Look.space.sm
    implicitHeight: Look.control.sm
    // Never left open on a page or monitor that moved on.
    onVisibleChanged: if (!visible)
        close()
    onEnabledChanged: if (!enabled)
        close()

    Rectangle {
        anchors.fill: parent
        radius: Look.radiusSmall
        color: Theme.surface

        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            x: Look.space.md
            spacing: Look.space.xs

            Icon {
                visible: root.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                name: root.icon
                size: Look.icon.sm
                color: Theme.outline
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "body"
                text: root.current?.text ?? root.none
            }
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: root.open ? "expand_less" : "expand_more"
                size: Look.icon.md
                color: Theme.outline
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggle()
        }
    }

    // The window-wide layer while open: the list, and a catcher under it.
    FocusScope {
        id: layer

        property bool shown: false

        parent: shown ? (root.Window.contentItem ?? root) : root
        anchors.fill: parent
        visible: shown
        z: 1000
        Keys.onEscapePressed: root.close()

        MouseArea {
            anchors.fill: parent
            onPressed: root.close()
            onWheel: wheel => {
                wheel.accepted = false;
                root.close();
            }
        }

        Surface {
            id: list
            width: Math.max(root.width, Look.fieldWidth / 2)
            height: Math.min(root.options.length, 6) * Look.control.sm + 2 * Look.space.xs
            level: "highest"
            floating: true
            radius: Look.radiusSmall

            StyledListView {
                anchors.fill: parent
                anchors.margins: Look.space.xs
                clip: true
                model: root.options

                delegate: ListRow {
                    required property var modelData
                    width: ListView.view.width
                    height: Look.control.sm
                    radius: Look.radiusSmall
                    selected: JSON.stringify(modelData.value) === JSON.stringify(root.value)
                    Accessible.name: modelData.text
                    onClicked: {
                        root.close();
                        root.picked(modelData.value);
                    }

                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Look.space.md
                        role: "body"
                        color: parent.fg
                        text: parent.modelData.text
                    }
                }
            }
        }
    }
}
