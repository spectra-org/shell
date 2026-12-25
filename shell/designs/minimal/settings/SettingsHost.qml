import Quickshell
import QtQuick
import "../../../modules/settings"

// The settings window, made while open. It goes a tick after closing:
// the hidden window writes where it was left first.
Scope {
    id: host

    property bool made: false

    Component.onCompleted: made = Settings.open

    Connections {
        target: Settings

        function onOpenChanged() {
            if (Settings.open)
                host.made = true;
            else
                Qt.callLater(() => {
                    host.made = Settings.open;
                });
        }
    }
    LazyLoader {
        active: host.made

        SettingsWindow {}
    }
}
