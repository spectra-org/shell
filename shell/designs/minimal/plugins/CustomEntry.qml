import QtQuick
import "../../../core"
import "../../../modules/plugins"
import ".."
import "../blocks"

// A command module's bar entry (184 PG3): its glyph over a short label
// (`alt` first, caption size, cut to the bar), in its own pill; "busy"
// turns an arc round the glyph. Empty (no layout space) while the module
// isn't running or has no value: a failed one hides (PE2), Settings ›
// Plugins says why. Hover opens the popout (the text, the tooltip, the
// menu's rows); a left click pins it when there is a menu, else runs
// on_click; right and middle clicks and the wheel run theirs.
//   name:    the module's name (`custom:<name>`)
//   popouts: the bar's BarPopoutState (null: no popout, e.g. the gallery)
//   view:    the module's value (default: live, Plugins.module(name))
Item {
    id: root

    property string name: ""
    property var popouts: null
    property var view: Plugins.module(name)

    readonly property bool empty: view === null
    readonly property string state_: view?.state ?? "on"
    readonly property bool lit: state_ === "on" || state_ === "busy"
    readonly property string label: Plugins.label(view)
    readonly property string key: "custom:" + name

    implicitHeight: pill.implicitHeight

    function has(op: string): bool {
        return (view?.actions ?? []).indexOf(op) >= 0;
    }
    function centre(): real {
        return root.mapToItem(null, 0, root.height / 2).y;
    }
    function pin(): void {
        if (root.popouts === null)
            return;
        if (view?.menu ?? false)
            Plugins.act("menu", root.name);
        root.popouts.pin("custom", root.key, root.name, root.centre());
    }

    Accessible.role: Accessible.Button
    Accessible.name: root.name + (root.label !== "" ? ", " + root.label : "")
    Accessible.onPressAction: root.pin()

    HoverHandler {
        onHoveredChanged: {
            if (root.popouts === null || root.empty)
                return;
            if (hovered) {
                if (root.view?.menu ?? false)
                    Plugins.act("menu", root.name);
                root.popouts.hover("custom", root.key, root.name, root.centre());
            } else {
                root.popouts.unhover(root.key);
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton && root.has("right_click"))
                Plugins.act("right_click", root.name);
            else if (mouse.button === Qt.RightButton)
                root.pin();
            else if (mouse.button === Qt.MiddleButton)
                Plugins.act("middle_click", root.name);
            else if (!(root.view?.menu ?? false) && root.has("click"))
                Plugins.act("click", root.name);
            else
                root.pin();
        }
        onWheel: wheel => {
            const op = wheel.angleDelta.y > 0 ? "scroll_up" : "scroll_down";
            if (root.has(op))
                Plugins.act(op, root.name);
        }
    }

    Pill {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        thickness: Look.barPillWidth
        spacing: 0

        Item {
            implicitWidth: Look.barWsSlot
            implicitHeight: Look.barWsSlot

            Ring {
                id: arc
                anchors.centerIn: parent
                visible: root.state_ === "busy"
                size: Look.barWsSlot
                thickness: Look.stroke.ring
                value: 0.3
                track: "transparent"

                RotationAnimation on rotation {
                    running: arc.visible
                    from: 0
                    to: 360
                    duration: 1000
                    loops: Animation.Infinite
                }
            }
            Icon {
                anchors.centerIn: parent
                // A process plugin's state may name no icon ("").
                name: root.view?.icon || "extension"
                size: Look.barIconSize
                filled: root.lit
                color: root.state_ === "error" ? Theme.error : root.state_ === "warn" ? Theme.tertiary : root.lit ? Theme.primary : Theme.outline
            }
        }
        Label {
            visible: text !== ""
            width: Look.barPillWidth
            horizontalAlignment: Text.AlignHCenter
            role: "caption"
            maximumLineCount: 2
            elide: Text.ElideRight
            color: root.state_ === "on" ? Theme.onSurface : Theme.onSurfaceVariant
            text: root.label
        }
    }
}
