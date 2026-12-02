pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../core"
import "../../modules/sharepicker"
import "../../modules/sharepicker/picker.js" as P
import "sharepicker"

// The share picker's design root (123: shell/share-picker.qml, started by
// spectra-share-picker for xdg-desktop-portal-hyprland). SP1's sheet over a
// scrim on the focused monitor, with the keyboard; Region hides it for the
// SR1 overlay on every screen. One answer, then the process quits
// (PickerLink); it cancels by itself a moment before the wrapper's timeout.
Scope {
    id: root

    readonly property string focused: Picker.focused !== "" ? Picker.focused : (Quickshell.screens[0]?.name ?? "")
    property bool region: Picker.settings.section === "region"
    property bool restore: Picker.settings.restore === true
    property int left: Picker.settings.timeout

    // SR1's state, shared by every screen's overlay.
    QtObject {
        id: host
        property string output: ""
        property var box: null
        readonly property string keys: root.focused
        function pick(output: string, box: var): void {
            host.output = box ? output : "";
            host.box = box;
        }
        function share(): void {
            if (host.box !== null)
                PickerLink.answer(P.choice("region", Object.assign({
                    output: host.output
                }, host.box), root.restore));
        }
        function back(): void {
            host.pick("", null);
            root.region = false;
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: {
            root.left--;
            // A second early, so the wrapper hears a cancel, not silence.
            if (root.left <= 1)
                PickerLink.cancel();
        }
    }

    Component.onCompleted: {
        // Connects to the wrapper now: it waits for `ready`.
        void PickerLink.path;
        Picker.claim();
    }

    LazyLoader {
        active: !root.region

        PanelWindow {
            screen: Quickshell.screens.find(s => s.name === root.focused) ?? Quickshell.screens[0] ?? null
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "spectra-share-picker"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"

            Rectangle {
                anchors.fill: parent
                color: Theme.surfaceContainerLowest
                opacity: 0.55
            }

            SharePickerSheet {
                id: sheet
                anchors.centerIn: parent
                width: implicitWidth
                height: implicitHeight
                outputs: Picker.outputs
                windows: Picker.windows
                workspaces: Picker.workspaces
                section: Picker.settings.section === "region" ? "screens" : Picker.settings.section
                restore: root.restore
                captures: Picker.captures
                shot: Picker.shot
                main: root.focused
                remaining: root.left <= 10 ? root.left : -1
                onAnswered: c => PickerLink.answer(c)
                onCancelled: PickerLink.cancel()
                onRegionAsked: root.region = true
                onRestoreToggled: root.restore = !root.restore
            }
            Component.onCompleted: sheet.forceActiveFocus()
        }
    }

    Variants {
        model: root.region ? Quickshell.screens : []

        RegionSelect {
            host: host
        }
    }
}
