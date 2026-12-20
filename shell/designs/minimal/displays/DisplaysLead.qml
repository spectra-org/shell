import QtQuick
import "../../../core"
import "../../../modules/displays"
import ".."
import "../blocks"

// The Displays page's controls in the band (182 DS1): the presets Extend /
// Mirror / Only <selected> (each tried live), Identify, and ⋮ with Copy as
// Lua / Nix, Copy the include line and Forget this set's layout.
Row {
    id: root

    readonly property var sel: Displays.output(Displays.selected)
    readonly property var running: Displays.outputs.map(o => o.now)
    readonly property int current: running.some(s => s.enabled && s.mirror) ? 1 : running.filter(s => s.enabled).length === 1 && running.length > 1 ? 2 : 0
    property bool menu: false

    spacing: Look.space.sm

    Segmented {
        anchors.verticalCenter: parent.verticalCenter
        interactive: Displays.trying === null && Displays.outputs.length > 1
        options: [
            {
                icon: "width_full",
                text: "Extend"
            },
            {
                icon: "content_copy",
                text: "Mirror"
            },
            {
                icon: "crop_square",
                text: "Only " + (root.sel?.number ?? "")
            }
        ]
        current: root.current
        onPicked: i => Displays.preset(["extend", "mirror", "only"][i], i === 2 ? Displays.selected : null)
    }
    IconButton {
        anchors.verticalCenter: parent.verticalCenter
        icon: "filter_1"
        accessibleName: "Identify"
        onClicked: Displays.identify()
    }
    Item {
        anchors.verticalCenter: parent.verticalCenter
        width: more.width
        height: more.height

        IconButton {
            id: more
            icon: "more_vert"
            kind: "plain"
            accessibleName: "More"
            onClicked: root.menu = !root.menu
        }
        Surface {
            visible: root.menu
            x: 0
            y: -height - Look.space.sm
            width: Look.fieldWidth * 0.8
            height: items.implicitHeight + 2 * Look.space.xs
            level: "highest"
            floating: true
            radius: Look.radiusSmall

            Column {
                id: items
                x: Look.space.xs
                y: Look.space.xs
                width: parent.width - 2 * Look.space.xs

                Repeater {
                    model: [
                        {
                            icon: "content_copy",
                            text: "Copy as Lua",
                            go: () => Displays.copy("lua")
                        },
                        {
                            icon: "content_copy",
                            text: "Copy as Nix",
                            go: () => Displays.copy("nix")
                        },
                        {
                            icon: "link",
                            text: "Copy the hyprland.lua line",
                            go: () => Displays.copy("line")
                        }
                    ].concat((Displays.info.profile ?? null) !== null ? [
                        {
                            icon: "delete",
                            text: "Forget this set's layout",
                            go: () => Displays.forget()
                        }
                    ] : [])

                    ListRow {
                        required property var modelData
                        width: parent.width
                        height: Look.control.sm + Look.space.xs
                        radius: Look.radiusSmall
                        Accessible.name: modelData.text
                        onClicked: {
                            root.menu = false;
                            modelData.go();
                        }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            x: Look.space.md
                            spacing: Look.space.sm

                            Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: parent.parent.modelData.icon
                                size: Look.icon.sm
                                color: Theme.onSurfaceVariant
                            }
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                role: "body"
                                text: parent.parent.modelData.text
                            }
                        }
                    }
                }
            }
        }
    }
}
