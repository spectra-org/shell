import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../../core"
import "../../../modules/displays"
import "../../../modules/settings"
import ".."
import "../blocks"

// The display settings' layers (182): the Keep? prompt on every monitor
// (CF1; Enter keeps, Esc goes back; the keyboard on the main one), Identify's
// number on every monitor, the Super+P picker on the focused one (QP1), and
// the "new monitors" pill on the main one. Each mapped only while shown.
Scope {
    id: root

    readonly property string mainName: Daemon.state?.roles?.main ?? ""

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: keep
            required property var modelData
            screen: modelData
            visible: Displays.trying !== null
            implicitWidth: card.implicitWidth
            implicitHeight: card.implicitHeight
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "spectra-displays-keep"
            WlrLayershell.keyboardFocus: modelData.name === root.mainName || root.mainName === "" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            color: "transparent"

            KeepCard {
                id: card
                anchors.fill: parent
                focus: true
                Keys.onReturnPressed: Displays.keep()
                Keys.onEnterPressed: Displays.keep()
                Keys.onEscapePressed: Displays.revert()
            }
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            readonly property var output: Displays.outputs.find(o => o.now.output === modelData.name) ?? null
            screen: modelData
            visible: Displays.identifying && output !== null
            implicitWidth: badge.implicitWidth + 2 * Look.space.xxl
            implicitHeight: badge.implicitHeight + 2 * Look.space.xxl
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "spectra-displays-identify"
            color: "transparent"
            mask: Region {}

            IdentifyBadge {
                id: badge
                anchors.centerIn: parent
                output: parent.output
            }
        }
    }

    PanelWindow {
        screen: Quickshell.screens.find(s => s.name === Displays.pickerScreen) ?? Quickshell.screens[0] ?? null
        visible: Displays.pickerOpen
        implicitWidth: picker.implicitWidth
        implicitHeight: picker.implicitHeight
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "spectra-displays-picker"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "transparent"

        PickerCard {
            id: picker
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const n = event.key - Qt.Key_1;
                if (n >= 0 && n < Displays.pickerOptions.length) {
                    Displays.pick(n);
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                    Displays.pickerIndex = (Displays.pickerIndex + 1) % Displays.pickerOptions.length;
                } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
                    Displays.pickerIndex = (Displays.pickerIndex + Displays.pickerOptions.length - 1) % Displays.pickerOptions.length;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    Displays.pick(Displays.pickerIndex);
                } else if (event.key === Qt.Key_Escape) {
                    Displays.closePicker();
                } else {
                    return;
                }
                event.accepted = true;
            }
        }
    }

    PanelWindow {
        screen: Quickshell.screens.find(s => s.name === root.mainName) ?? null
        anchors.top: true
        visible: screen !== null && Displays.notice && !Settings.open
        implicitWidth: pill.implicitWidth + 2 * Look.space.lg
        implicitHeight: pill.implicitHeight + Look.space.lg
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "spectra-toast"
        color: "transparent"

        Surface {
            id: pill
            anchors.horizontalCenter: parent.horizontalCenter
            y: Look.space.lg
            implicitWidth: row.implicitWidth + Look.space.lg + Look.space.xs
            implicitHeight: Look.control.md
            radius: height / 2
            level: "normal"
            floating: true

            Row {
                id: row
                anchors.verticalCenter: parent.verticalCenter
                x: Look.space.lg
                spacing: Look.space.sm

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "desktop_windows"
                    size: Look.icon.md
                    color: Theme.primary
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "body"
                    text: "New monitors"
                }
                Button {
                    anchors.verticalCenter: parent.verticalCenter
                    size: "sm"
                    text: "Arrange"
                    onClicked: {
                        Displays.notice = false;
                        Settings.show("displays");
                    }
                }
            }
        }
    }
}
