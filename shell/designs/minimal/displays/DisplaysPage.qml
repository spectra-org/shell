import QtQuick
import "../../../core"
import "../../../modules/displays"
import ".."
import "../blocks"

// Settings › Displays (182 DS1): notices, the map, the selected monitor's
// name, its options. The band: presets, Identify and ⋮ (DisplaysLead),
// Reset, Apply. Apply tries the draft live; the Keep? prompt (CF1) asks on
// every monitor.
Item {
    id: root

    readonly property bool fill: true
    readonly property bool hasMain: true
    readonly property string mainText: "Apply"
    readonly property string mainIcon: "check"
    readonly property bool mainEnabled: Displays.dirty && Displays.trying === null
    readonly property string extraText: Displays.dirty && Displays.trying === null ? "Reset" : ""
    readonly property string extraIcon: ""
    readonly property Component lead: Component {
        DisplaysLead {}
    }
    readonly property var sel: Displays.output(Displays.selected)

    function main(): void {
        Displays.apply();
    }
    function extra(): void {
        Displays.reset();
    }

    implicitHeight: column.implicitHeight

    Column {
        id: column
        width: parent.width
        spacing: Look.space.sm

        DisplayNotice {
            visible: (Displays.info.error ?? null) !== null
            kind: "error"
            text: Displays.info.error ?? ""
        }
        DisplayNotice {
            visible: Displays.info.loaded === false && (Displays.info.profile ?? null) !== null
            text: "Kept, but not after a restart: your hyprland.lua does not load Spectra's displays file yet. Add one line, or copy the layout as Nix."
            action: "Copy line"
            onAct: Displays.copy("line")
        }
        DisplayNotice {
            visible: Displays.newSet && Displays.trying === null
            icon: "desktop_windows"
            text: "New monitors: arrange them, Apply and Keep; this set gets the layout back whenever it is plugged in."
        }
        DisplayMap {
            width: parent.width
        }
        Item {
            width: parent.width
            height: Look.control.sm - Look.space.xs

            Row {
                id: name
                anchors.verticalCenter: parent.verticalCenter
                x: Look.space.xs
                spacing: Look.space.sm

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "desktop_windows"
                    size: Look.icon.sm
                    color: Theme.primary
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "label"
                    color: Theme.onSurfaceVariant
                    text: root.sel ? root.sel.number + " · " + (root.sel.panel ? "Built-in" : root.sel.model || root.sel.now.output) : ""
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "bodySmall"
                    color: Theme.outline
                    text: root.sel?.now.output ?? ""
                }
            }
            Rectangle {
                anchors.left: name.right
                anchors.leftMargin: Look.space.sm
                anchors.right: state.left
                anchors.rightMargin: Look.space.sm
                anchors.verticalCenter: parent.verticalCenter
                height: Look.stroke.hairline
                color: Theme.outlineVariant
            }
            Row {
                id: state
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Look.space.xs

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: Displays.dirty ? "edit" : "check_circle"
                    size: Look.icon.sm
                    color: Displays.dirty ? Theme.yellow : Theme.green
                    visible: Displays.dirty || (Displays.info.profile ?? null) !== null
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "bodySmall"
                    color: Theme.outline
                    text: Displays.trying ? "Trying · keep it within " + Displays.secondsLeft + " s" : Displays.dirty ? Displays.changes + (Displays.changes === 1 ? " change" : " changes") : (Displays.info.profile ?? null) !== null ? "Applied · kept" : ""
                }
            }
        }
        DisplayOptions {
            width: parent.width
        }
    }
}
